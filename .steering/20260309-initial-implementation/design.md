# design.md

## 1. 設計目的
`requirements.md` を満たすため、dev環境向け閉域EKS基盤のTerraform実装設計を定義する。

## 2. 変更対象
| 区分 | 対象 |
|---|---|
| ルートモジュール | `infra/envs/dev` |
| 子モジュール | `infra/modules/network`, `infra/modules/egress_control`, `infra/modules/kubernetes`, `infra/modules/operations` |
| 永続ドキュメント | 追加更新なし（承認済み `docs/` を設計入力として使用） |

## 3. 実装アーキテクチャ
### 3.1 モジュール責務
| module | 主責務 | 主な作成リソース |
|---|---|---|
| `network` | VPCと閉域接続基盤 | VPC, Subnet, Route Table, VPC Endpoint |
| `egress_control` | 外向き通信制御 | Network Firewall, Firewall Policy, Rule Group, NAT Gateway, Egress Route |
| `kubernetes` | EKS基盤 | EKS Cluster(Private endpoint), Auto Mode設定, GPU Managed Node Group |
| `operations` | 運用入口 | bastion EC2, IAM Role/Instance Profile, SSM接続設定, kubectl実行基盤 |

### 3.2 依存関係
`envs/dev/main.tf` で以下順序に依存解決する。
1. `module.network`
2. `module.egress_control`（`network` outputsを入力）
3. `module.kubernetes`（`network` outputsを入力）
4. `module.operations`（`network` と `kubernetes` outputsを入力）

## 4. 詳細設計
### 4.1 network module
入力:
- region: `ap-northeast-3`
- azs: `ap-northeast-3a`, `ap-northeast-3c`
- vpc_cidr: `10.20.0.0/16`
- subnet cidr:
  - `private-app-a`: `10.20.0.0/19`
  - `private-app-b`: `10.20.32.0/19`
  - `private-endpoint-a`: `10.20.64.0/24`
  - `firewall-a`: `10.20.65.0/24`
  - `public-nat-a`: `10.20.66.0/24`

設計:
- VPCはDNS hostnames/supportを有効化
- `private-app-a` を運用サブネット（bastion + 実ノード配置）
- `private-app-b` はEKS要件充足サブネット（通常時ノードなし）
- AWSサービス接続用VPC Endpointを作成
  - Interface: `ssm`, `ssmmessages`, `ec2messages`, `ecr.api`, `ecr.dkr`, `logs`, `sts`
  - Gateway: `s3`
  - Interface Endpointは `private_dns_enabled=true` とし、最小許可の専用SGを付与する

出力:
- `vpc_id`
- `private_subnet_ids`
- `endpoint_subnet_id`
- `firewall_subnet_id`
- `public_nat_subnet_id`
- `private_route_table_ids`
- `igw_id`

### 4.2 egress_control module
入力:
- `vpc_id`
- `private_route_table_ids`
- `firewall_subnet_id`
- `public_nat_subnet_id`
- `igw_id`
- `allowed_fqdns`（Docker Hub許可ドメイン）

設計:
- Network Firewallをfirewallサブネットに配置
- Stateful Rule Groupで許可ドメインのみ許可し、デフォルト拒否
- NAT Gatewayをpublic-natサブネットに配置
- privateルートテーブルの0.0.0.0/0をNetwork Firewall endpointへ向ける
- Firewall通過後の経路をNAT -> IGWへ設定

ルートテーブル方針:
| 対象サブネット | 宛先 | ターゲット |
|---|---|---|
| `private-app-*` | `0.0.0.0/0` | Network Firewall endpoint |
| `firewall-a` | `0.0.0.0/0` | NAT Gateway |
| `public-nat-a` | `0.0.0.0/0` | Internet Gateway |

許可ドメイン初期値:
- `docker.io`
- `registry-1.docker.io`
- `auth.docker.io`
- `index.docker.io`
- `hub.docker.com`
- `production.cloudflare.docker.com`

### 4.3 kubernetes module
入力:
- `cluster_name`: `internal-k8s-poc-dev-eks`
- `vpc_id`
- `cluster_subnet_ids`: `private-app-a`, `private-app-b`
- `node_subnet_ids`: `private-app-a`
- GPU Node Group設定:
  - instance: `g5.xlarge`
  - min/desired/max: `0/0/1`
  - taint: `nvidia.com/gpu=true:NoSchedule`

設計:
- EKSはPrivate endpointのみ（public無効）
- systemノードはEKS Auto Modeで最小構成を維持（通常時1ノード相当を確保する設定）
- GPUはEKS Managed Node Groupで分離
- GPUノードにlabel/taintを付与
- EBS暗号化を有効化

出力:
- `cluster_name`
- `cluster_endpoint`
- `cluster_ca_data`
- `cluster_security_group_id`
- `gpu_nodegroup_name`

### 4.4 operations module
入力:
- `vpc_id`
- `bastion_subnet_id`（`private-app-a`）
- `cluster_name`
- `cluster_endpoint`

設計:
- bastionはAmazon Linux系AMIで作成
- パブリックIPなし、SSH ingressなし、SSM接続のみ
- インスタンスロールに以下を付与
  - SSM接続権限（`AmazonSSMManagedInstanceCore`）
  - EKS操作権限（`aws eks update-kubeconfig` と `kubectl` 利用用）
- EKS Access Entryでbastionロールを `cluster-admin` 相当として登録する
- bastion上で以下を実行可能にする
  - `aws eks update-kubeconfig`
  - `kubectl get nodes`
  - テストJob投入

## 5. 実装アプローチ
1. `envs/dev` の Terraform 基本骨格（provider/backend/locals/variables）を作成
2. `network` を実装し `terraform validate` 実施
3. `egress_control` を実装し `terraform validate` 実施
4. `kubernetes` を実装し `terraform validate` 実施
5. `operations` を実装し `terraform validate` 実施
6. ルートモジュール接続後に `terraform plan -out=tfplan` 実施
7. ユーザー承認後に `terraform apply tfplan`
8. 受け入れ条件の動作確認を実施し `tasklist.md` に記録

## 6. 検証設計
### 6.1 静的検証
- `terraform init`
- `terraform fmt`
- `terraform validate`
- `terraform plan -out=tfplan`

### 6.2 動作検証
1. bastion SSM接続: `aws ssm start-session --target <bastion-instance-id>`
2. bastion上で `kubectl get nodes -o wide`
3. テストJob投入:
   - `kubectl apply -f infra/tests/dockerhub-pull-test-job.yaml`
   - `kubectl wait --for=condition=complete job/dockerhub-pull-test --timeout=180s`
   - `kubectl logs job/dockerhub-pull-test`
4. 許可通信確認: `curl -I --max-time 10 https://registry-1.docker.io`
5. 拒否通信確認: `curl -I --max-time 10 https://example.com`（失敗が期待値）

## 7. リスクと対策
| リスク | 影響 | 対策 |
|---|---|---|
| Docker Hub許可ドメイン不足 | image pull失敗 | 通信ログで不足FQDNを特定し、許可リストを更新 |
| EKS Auto Mode設定差異 | systemノード起動失敗 | module version固定、planで差分確認、必要時に設定キーを再調整 |
| bastionにkubectl未整備 | 受け入れ試験失敗 | 初期設定で `aws eks update-kubeconfig` と `kubectl` 実行を明示検証 |

## 8. ロールバック計画
- `apply` 前: 破壊的コマンドは使わず、修正コミットで前進対応する
- `apply` 後の機能不具合: 修正コードで再 `plan` / `apply` し前進ロールバック
- 破壊的ロールバック（`destroy`）は行わない。必要時は別途ユーザー承認を取得する
