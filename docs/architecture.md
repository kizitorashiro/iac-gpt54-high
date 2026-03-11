# アーキテクチャ設計書

## 1. 対象と前提
- 対象クラウド: AWS
- 対象環境: dev のみ
- 想定ワークロード: 社内向けKubernetesワークロード、GPU利用ワークロード、テスト用Job投入
- ネットワーク方針: インターネットからの到達経路なし、外向き通信は明示許可のみ
- AZ方針: EKSクラスター作成要件を満たすためサブネットは2AZで確保し、ワーカーノードはdevコスト最適化のため1AZ運用を基本とする

## 2. 全体構成
```mermaid
flowchart LR
  Internet[(Internet)]
  DockerHub[(Docker Hub)]

  subgraph AWS["AWS (dev)"]
    subgraph VPC["VPC"]
      subgraph PrivateSubnetA["Private App Subnet (AZ-a)"]
        Bastion["EC2 bastion\n(SSM only)"]
        SysPool["System Node Pool\n(EKS Auto Mode)"]
        GPUPool["GPU MNG\n(g5.xlarge, manual, desired=0)"]
      end

      subgraph PrivateSubnetB["Private App Subnet (AZ-b)"]
        Spare["EKS要件用サブネット\n(node配置なし)"]
      end

      subgraph ControlPlane["EKS Control Plane"]
        EKSCP["Private Endpoint"]
      end

      subgraph EndpointSubnet["Endpoint Subnet"]
        VPCE["VPC Endpoints\n(SSM/ECR/STS/Logs/S3 etc.)"]
      end

      subgraph EgressSubnet["Egress Subnet"]
        NFWEP["Network Firewall Endpoint"]
        NAT["NAT Gateway"]
      end
    end

    IGW["Internet Gateway\n(attached to VPC)"]

    SSM[AWS Systems Manager]
    ECR[Amazon ECR]
    STS[AWS STS]
    CW[CloudWatch Logs]
    S3[Amazon S3]
  end

  Bastion -->|kubectl| EKSCP
  SysPool -->|Kubernetes API| EKSCP
  GPUPool -->|Kubernetes API| EKSCP

  Bastion --> VPCE
  SysPool --> VPCE
  GPUPool --> VPCE
  VPCE --> SSM
  VPCE --> ECR
  VPCE --> STS
  VPCE --> CW
  VPCE --> S3

  Bastion --> NFWEP
  SysPool --> NFWEP
  GPUPool --> NFWEP
  NFWEP --> NAT
  NAT --> IGW
  IGW --> Internet
  Internet --> DockerHub
```

## 3. コンポーネント設計
| コンポーネント | 設計 |
|---|---|
| VPC | dev専用VPCを1つ作成し、EKS要件のため2AZサブネットを確保する（ノードは基本1AZ運用） |
| EKSクラスター | Private Endpointのみ有効（Public Endpoint無効） |
| システムノードプール | EKS Auto Modeで管理、最小構成で運用 |
| GPUノードプール | EKS Managed Node Group、`g5.xlarge`、手動管理、初期台数0、GPU専用taintを付与 |
| Job投入EC2（bastion） | 同一VPC内に配置、SSM経由のみ管理アクセス、`kubectl` で保守運用可能 |
| 外向き通信制御 | 通信経路をNetwork Firewall Endpoint + NAT経由に集約し、許可先のみ通信可能にする |
| AWSサービス接続 | 必要サービスはVPC Endpoint経由で接続し、原則インターネット非経由とする |

## 4. ネットワーク設計
### 4.1 サブネット方針
- VPC CIDR: `10.20.0.0/16`
- `private-app-a` サブネット（AZ-a）: `10.20.0.0/19`（EKSノードおよびbastionを配置）
- `private-app-b` サブネット（AZ-b）: `10.20.32.0/19`（EKSクラスター要件充足用、通常時ノード配置なし）
- `private-endpoint-a` サブネット（AZ-a）: `10.20.64.0/24`（Interface VPC Endpointを配置）
- `egress-a` サブネット（AZ-a）: `10.20.65.0/24`（NAT GatewayとNetwork Firewall関連リソースを配置）

### 4.2 ルーティング方針
- `private-app` からAWSサービス向け通信はVPC Endpointを優先
- `private-app` から外部向け実トラフィックは `Network Firewall Endpoint -> NAT Gateway -> IGW` の経路に統一
- インバウンドは外部公開しない（ALB/NLBのインターネット公開なし）

### 4.3 外向き通信ホワイトリスト（dev）
| 通信元 | 許可先 | ポート | 用途 |
|---|---|---|---|
| EKSノード/Pod | Docker Hub関連ドメイン（docker.io全体） | TCP/443 | テスト用イメージ取得 |
| bastion | Docker Hub関連ドメイン（docker.io全体） | TCP/443 | テスト用イメージ取得/検証 |

補足:
- 上記以外のインターネット向け通信は拒否
- AWSサービス向けはVPC Endpoint経由のみ許可

### 4.4 VPC Endpoint方針
最小構成として以下を利用する（詳細は実装時に最終確定）。
- Interface Endpoint: `ssm`, `ssmmessages`, `ec2messages`, `ecr.api`, `ecr.dkr`, `logs`, `sts`
- Gateway Endpoint: `s3`

## 5. Kubernetes/EKS設計
### 5.1 APIアクセス
- `endpointPrivateAccess=true`
- `endpointPublicAccess=false`
- bastionからのみ運用アクセスを行う（VPC外からのAPIアクセス経路なし）

### 5.2 ノードプール
| 種別 | 管理方式 | インスタンス | スケール方針 | 備考 |
|---|---|---|---|---|
| System | EKS Auto Mode | AWSマネージド選定 | 最小構成 | システム系ワークロードを収容 |
| GPU | EKS Managed Node Group（手動管理） | `g5.xlarge` | 初期 `desired=0`（必要時手動増加） | taintでGPU専用化 |

GPUノード設定:
- taint: `nvidia.com/gpu=true:NoSchedule`
- label例: `workload-type=gpu`

## 6. セキュリティ設計
### 6.1 IAM/認可
- bastionインスタンスプロファイルにSSM接続用権限を付与
- bastion実行ロールにEKS操作権限を付与し、クラスター上は `cluster-admin` を割り当てる
- ノードロールは最小権限で分離（system/gpuで必要に応じて分割）

### 6.2 通信制御
- Security Groupは最小許可
- bastionへのSSH（22/tcp）公開は禁止
- EKS APIはPrivate Endpointのみ
- 外向き通信はホワイトリスト制御の経路に限定

### 6.3 暗号化/監査
- EBS暗号化を有効化
- EKS監査ログはPoCフェーズでは無効
- CloudTrail/SSMログはAWS標準機能を利用

## 7. 運用設計
### 7.1 bastion運用
- 管理者はSSM Session Managerでbastionへ接続する
- bastion上のAWS認証は `.aws/credentials` のプロファイル情報を利用する
- bastion上の `kubectl` からクラスター保守運用を行う
- bastionはJob投入の実行起点として利用する

### 7.2 GPU運用
- 通常時はGPUノード0台
- GPUジョブ実行時に手動でdesired台数を増やし、実行後に0へ戻す

## 8. docs/steeringへの引き継ぎ事項
- 本書は要件に基づく恒久設計を定義する
- 検証手順、作業順序、実行コマンドは `.steering/*` の `requirements.md` / `design.md` / `tasklist.md` で定義する
- Terraform backendの具体設定は `docs/terraform-guidelines.md` で定義する
