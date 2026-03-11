# requirements.md

## 1. 作業目的
dev環境向けの初回Terraform実装を開始するために、閉域EKS基盤（system/gpuノード、bastion、egress制御）をコード化する。

## 2. 対象スコープ
- 対象環境は `dev` のみ
- Terraformコード作成対象は以下
  - `infra/envs/dev`（ルートモジュール）
  - `infra/modules/network`
  - `infra/modules/egress_control`
  - `infra/modules/kubernetes`
  - `infra/modules/operations`
- EKSはPrivate Endpointのみ
- システムノードはAuto Mode最小構成
- GPUノードはManaged Node Group（`g5.xlarge`、初期 `desired=0`、taintあり）
- bastionはSSM接続のみ、`kubectl` でクラスター保守可能
- 外向き通信はNetwork Firewall + NAT経由で制御し、Docker Hub関連ドメインのみ許可
- AWSサービス向け通信はVPC Endpoint経由

## 3. 非スコープ
- `staging` / `prod` 環境構築
- 可用性/SLA最適化（PoC外）
- `terraform destroy` / `import` の実行

## 4. 入力仕様（固定値）
- Region: `ap-northeast-3`
- AZ: `ap-northeast-3a`, `ap-northeast-3c`
- VPC CIDR: `10.20.0.0/16`
- Subnet CIDR:
  - `private-app-a`: `10.20.0.0/19`
  - `private-app-b`: `10.20.32.0/19`
  - `private-endpoint-a`: `10.20.64.0/24`
  - `egress-a`: `10.20.65.0/24`
- EKS Cluster名: `internal-k8s-poc-dev-eks`
- ノード設定:
  - system（Auto Mode）: 最小構成 `min=1, desired=1, max=2`
  - gpu（Managed Node Group）: `g5.xlarge`, `min=0, desired=0, max=1`, taint=`nvidia.com/gpu=true:NoSchedule`
- Docker Hub許可先（初期値）:
  - `docker.io`
  - `registry-1.docker.io`
  - `auth.docker.io`
  - `index.docker.io`
  - `hub.docker.com`
  - `production.cloudflare.docker.com`
- backend設定:
  - bucket: `iac-agent-trial-tfstate-apne3`
  - key: `internal-k8s-poc/dev/terraform.tfstate`
  - dynamodb_table: `iac-agent-trial-terraform-locks`

## 5. 制約事項
- すべてTerraformで実装する
- モジュール間依存は `envs/dev/main.tf` で受け渡す
- 公式モジュールは以下を使用する
  - `terraform-aws-modules/vpc/aws`
  - `terraform-aws-modules/eks/aws`
- 機密値はコードに直書きしない
- `terraform fmt` / `validate` / `plan` は実施する

## 6. apply前提条件
- `terraform apply` はユーザー承認後にのみ実行する
- backend用S3/DynamoDBが事前作成済みであること
- 実行前に以下で対象アカウントを確認すること
  - `aws sts get-caller-identity`
- `terraform init -backend-config=backend/dev.hcl` が成功していること

## 7. 受け入れ条件（本作業単位）
- `infra/envs/dev` と `infra/modules/*` の初期コードが作成されている
- `terraform init` / `terraform fmt` / `terraform validate` が通る
- `terraform plan` が実行でき、意図したリソース差分のみが表示される
- EKSがPrivate Endpoint構成であることをコード上で確認できる
- GPU MNGが `g5.xlarge` / `desired=0` / taint設定で定義されている
- bastionがSSM接続前提（SSH無効）で定義されている
- Network Firewall + NAT経由のegress制御が定義されている
- `terraform apply`（ユーザー承認後）後に、以下の動作確認が成功すること

### 7.1 動作確認項目（コマンド/合格条件）
1. bastionへのSSM接続
   - コマンド: `aws ssm start-session --target <bastion-instance-id>`
   - 合格条件: セッション開始できること

2. bastionからEKSへkubectl接続
   - コマンド: `kubectl get nodes -o wide`
   - 合格条件: ノード一覧を取得できること（エンドポイント接続エラーにならない）

3. テストJob実行（image pull + Job完了）
   - 固定仕様:
     - namespace: `default`
     - job名: `dockerhub-pull-test`
     - image: `busybox:1.36`
     - command: `["sh","-c","echo test-ok"]`
   - コマンド:
     - `kubectl apply -f <test-job-manifest>`
     - `kubectl wait --for=condition=complete job/dockerhub-pull-test --timeout=180s`
     - `kubectl logs job/dockerhub-pull-test`
   - 合格条件: Jobが`Complete`になり、ログに `test-ok` が出力されること

4. 許可ドメイン通信確認（許可系）
   - コマンド（bastion上）: `curl -I --max-time 10 https://registry-1.docker.io`
   - 合格条件: HTTPレスポンスを受信できること（タイムアウトしない）

5. 未許可ドメイン通信確認（拒否系）
   - コマンド（bastion上）: `curl -I --max-time 10 https://example.com`
   - 合格条件: 接続失敗またはタイムアウトとなること

## 8. 完了後の確認
- `tasklist.md` の全タスク完了チェック
- 動作確認結果（成功/失敗、実行コマンド、対象リソースID）を `tasklist.md` に記録
- `terraform plan` 差分なし（再実行時）
- 必要があれば `docs/` への反映漏れがないことを確認
