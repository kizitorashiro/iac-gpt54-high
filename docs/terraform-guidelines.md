# Terraform開発ガイドライン

本ドキュメントは `terraform-guidelines-base.md` をベースに、当プロジェクト（AWS / dev環境 / 閉域EKS）向けの具体ルールを定義する。

## 1. スコープ
- クラウドプロバイダー: AWS
- 対象環境: dev のみ
- 本フェーズでは `staging` / `prod` は対象外
- 対象リージョン: `ap-northeast-3`
- AZ方針: EKS要件充足のため2AZ（`ap-northeast-3a`, `ap-northeast-3c` を第一候補。利用不可時は利用可能な先頭2AZを採用）

## 1.1 実行コンテキスト標準
- Terraform/AWS CLIは `AWS_PROFILE` を明示して実行する
- apply前に対象アカウントを必ず確認する

```bash
export AWS_PROFILE=<dev-profile>
export AWS_REGION=ap-northeast-3
aws sts get-caller-identity
```

## 2. ディレクトリ構成
```text
infra/
├── envs/
│   ├── dev/
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   └── terraform.tfvars
│   ├── staging/   # 将来用（本フェーズ未使用）
│   └── prod/      # 将来用（本フェーズ未使用）
└── modules/
    ├── network/          # VPC, subnet, route, endpoint
    ├── egress_control/   # Network Firewall, NAT, egress route
    ├── kubernetes/       # EKS cluster, node pools
    └── operations/       # bastion EC2, SSM, kubectl運用基盤
```

ルール:
- `modules/` は1モジュール1責務
- モジュール名はサービス名ではなく役割名を使う
- モジュール間参照は `envs/dev/main.tf` 経由で outputs/variables を受け渡す

## 3. 使用バージョン
`infra/envs/dev/main.tf` に以下を定義する。

```hcl
terraform {
  required_version = "~> 1.8.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}
```

```hcl
# 公式モジュールを利用する場合のバージョン固定例
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"
}

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.0"
}
```

補足:
- バージョン更新時は `terraform init -upgrade` を実施し `.terraform.lock.hcl` を更新する
- 上記バージョンで要件実装に不足がある場合は、`docs/` を更新してから上げる

## 4. 公式モジュール利用方針
| 対象 | 利用モジュール | 方針 |
|---|---|---|
| VPC/サブネット | `terraform-aws-modules/vpc/aws` | 本プロジェクトで使用する。閉域ルーティングは要件に合わせて明示設定する |
| EKS | `terraform-aws-modules/eks/aws` | 本プロジェクトで使用する。Private Endpoint、Auto Mode、Managed Node Group要件を満たす設定を行う |
| Network Firewall | 公式モジュールなし（または限定的） | 自作モジュール `egress_control` で明示的に管理する |
| bastion/SSM | 自作モジュール `operations` | 役割が限定されるため自作で管理する |

## 5. 命名規則
リソース命名は以下を標準とする。

```text
{system}-{env}-{role}[-{suffix}]
```

具体値:
- `system`: `internal-k8s-poc`
- `env`: `dev`

命名例:
- VPC: `internal-k8s-poc-dev-vpc`
- EKS Cluster: `internal-k8s-poc-dev-eks`
- bastion EC2: `internal-k8s-poc-dev-bastion`
- GPU Node Group: `internal-k8s-poc-dev-gpu-ng`

## 6. タグ戦略
全リソースに以下タグを付与する。

```text
Environment = "dev"
Project     = "iac-agent-trial"
System      = "internal-k8s-poc"
ManagedBy   = "terraform"
```

## 7. stateバックエンド
バックエンドはS3 + DynamoDBロックを採用する。バックエンドリソースは本体インフラと分離し、事前作成する。

```hcl
terraform {
  backend "s3" {
    bucket         = "iac-agent-trial-tfstate-apne3"
    key            = "internal-k8s-poc/dev/terraform.tfstate"
    region         = "ap-northeast-3"
    dynamodb_table = "iac-agent-trial-terraform-locks"
    encrypt        = true
  }
}
```

ルール:
- `bucket`, `dynamodb_table` は事前作成した値を使用する
- stateは環境単位で分離する（devは `internal-k8s-poc/dev/terraform.tfstate`）
- backendパラメータの実値は `.tf` 直書きせず、`-backend-config` で注入する

命名規則:
- S3 bucket: `iac-agent-trial-tfstate-apne3`
- DynamoDB table: `iac-agent-trial-terraform-locks`
- state key: `internal-k8s-poc/dev/terraform.tfstate`

実行方法（推奨）:
```bash
terraform init \
  -backend-config=backend/dev.hcl
```

`backend/dev.hcl` の管理:
- Git管理しない（機密/運用依存値を含むため）
- `backend/dev.hcl.example` をGit管理し、必須キーを明示する

### 7.1 backendリソース作成手順（AWS CLI）
前提:
- `AWS_PROFILE` と `AWS_REGION=ap-northeast-3` を設定済み
- 作成先アカウントは `aws sts get-caller-identity` で確認済み

```bash
# 変数設定
BUCKET_NAME="iac-agent-trial-tfstate-apne3"
LOCK_TABLE_NAME="iac-agent-trial-terraform-locks"
REGION="ap-northeast-3"

# 1) S3 bucket作成
aws s3api create-bucket \
  --bucket "${BUCKET_NAME}" \
  --region "${REGION}" \
  --create-bucket-configuration LocationConstraint="${REGION}"

# 2) バージョニング有効化
aws s3api put-bucket-versioning \
  --bucket "${BUCKET_NAME}" \
  --versioning-configuration Status=Enabled

# 3) 暗号化有効化（SSE-S3）
aws s3api put-bucket-encryption \
  --bucket "${BUCKET_NAME}" \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

# 4) パブリックアクセスを全面ブロック
aws s3api put-public-access-block \
  --bucket "${BUCKET_NAME}" \
  --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

# 5) DynamoDBロックテーブル作成
aws dynamodb create-table \
  --table-name "${LOCK_TABLE_NAME}" \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region "${REGION}"

# 6) 作成確認
aws s3api head-bucket --bucket "${BUCKET_NAME}"
aws dynamodb describe-table --table-name "${LOCK_TABLE_NAME}" --region "${REGION}"
```

注意:
- S3 bucket名はグローバル一意。重複時は命名規則に従い接尾辞を追加する
- backend作成後に `backend/dev.hcl` を実値で作成し、`terraform init -backend-config=backend/dev.hcl` を実行する

## 8. 変数/アウトプット規約
- 全変数に `description`, `type`, `validation` を記載
- `any` 型は原則使用しない
- 機密情報は変数で受けず、必要に応じてAWS管理サービス（例: SSM Parameter Store）を `data` 参照する
- 他モジュール連携に必要な値のみ `outputs.tf` で公開する
- 機密性のある出力は `sensitive = true` を設定する

## 9. モジュール依存関係
### 9.1 依存構造
```text
envs/dev/main.tf
  ├── module "network"
  │     └── outputs: vpc_id, private_subnet_ids, endpoint_subnet_ids, egress_subnet_ids
  ├── module "egress_control"
  │     └── inputs : vpc_id, private_route_table_ids, egress_subnet_ids
  ├── module "kubernetes"
  │     └── inputs : vpc_id, cluster_subnet_ids, node_subnet_ids
  └── module "operations"
        └── inputs : vpc_id, bastion_subnet_id, cluster_name, cluster_endpoint
```

### 9.2 必須入力/出力（最小セット）
| module | 必須inputs | 主要outputs |
|---|---|---|
| `network` | `vpc_cidr`, `private_app_a_cidr`, `private_app_b_cidr`, `endpoint_cidr`, `egress_cidr`, `region`, `azs` | `vpc_id`, `private_subnet_ids`, `private_route_table_ids`, `endpoint_subnet_ids`, `egress_subnet_ids` |
| `egress_control` | `vpc_id`, `private_route_table_ids`, `egress_subnet_id`, `allowed_fqdns` | `firewall_arn`, `egress_route_status` |
| `kubernetes` | `cluster_name`, `vpc_id`, `cluster_subnet_ids`, `node_subnet_ids`, `gpu_instance_type`, `gpu_desired`, `gpu_min`, `gpu_max` | `cluster_name`, `cluster_endpoint`, `cluster_security_group_id`, `gpu_nodegroup_name` |
| `operations` | `vpc_id`, `bastion_subnet_id`, `cluster_name`, `instance_profile_name` | `bastion_instance_id`, `bastion_role_arn` |

## 10. Terraform操作フロー
実装中は以下を随時実行する。

```bash
terraform init
terraform fmt
terraform validate
```

apply前は必ず以下を実行し、差分を確認する。

```bash
terraform plan -out=tfplan
```

運用ルール:
- `terraform apply tfplan` はユーザー承認後にのみ実施
- `terraform destroy` はユーザー承認後にのみ実施
- `terraform import` はユーザー承認後にのみ実施
- `plan/apply` 前に `aws sts get-caller-identity` でアカウント確認を実施する

## 11. セキュリティ実装ルール
- EKS APIはPrivate Endpointのみ（Public無効）
- bastionへの管理アクセスはSSMのみ（SSH公開禁止）
- EBS暗号化を有効化
- 外向き通信は `Network Firewall Endpoint -> NAT Gateway -> IGW` 経路に限定
- AWSサービス向け通信はVPC Endpointを優先
- 外部向け許可先はdev用途のDocker Hub関連ドメインのみに限定

Docker Hub許可先（初期値）:
- `docker.io`
- `registry-1.docker.io`
- `auth.docker.io`
- `index.docker.io`
- `hub.docker.com`
- `production.cloudflare.docker.com`

運用ルール:
- image pull失敗時は通信ログから不足FQDNを特定し、`architecture.md` と本書を更新してから許可追加する

## 12. CLIによるリソース検証コマンド例
以下は `terraform apply` 後の確認で使用する。

```bash
# 対象アカウント確認
aws sts get-caller-identity

# EKS endpointがprivateのみであること
aws eks describe-cluster \
  --name internal-k8s-poc-dev-eks \
  --query "cluster.resourcesVpcConfig.{private:endpointPrivateAccess,public:endpointPublicAccess}"

# Node group状態確認（GPU含む）
aws eks list-nodegroups --cluster-name internal-k8s-poc-dev-eks
aws eks describe-nodegroup --cluster-name internal-k8s-poc-dev-eks --nodegroup-name internal-k8s-poc-dev-gpu-ng

# bastionがSSM管理対象であること
aws ssm describe-instance-information \
  --query "InstanceInformationList[?PingStatus=='Online'].[InstanceId,PlatformType]"

# Network Firewallのステータス確認
aws network-firewall describe-firewall --firewall-name internal-k8s-poc-dev-egress-fw

# kubectl疎通確認（bastion上で実行）
kubectl get nodes -o wide
kubectl get pods -A

# 許可通信確認（bastion上で実行）
curl -I https://registry-1.docker.io

# 拒否通信確認（bastion上で実行、失敗すること）
curl -I --max-time 10 https://example.com
```

## 13. git管理ルール
- `.terraform.lock.hcl` はコミットする
- `.terraform/`, `*.tfplan`, `*.tfstate*`, `terraform.tfvars`, `*.auto.tfvars` はコミットしない
- 本リポジトリの `.gitignore` ルールを遵守する
- `terraform.tfvars.example` と `backend/dev.hcl.example` はコミットする
