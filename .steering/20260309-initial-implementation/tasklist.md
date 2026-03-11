# tasklist.md

## 0. 進め方
- 本タスクリストは `requirements.md` / `design.md` に基づいて更新する
- 完了したタスクはチェックを付ける
- 実行コマンドと結果（リソースID、確認結果）は本ファイルに追記する
- `terraform apply` / `destroy` / `import` はユーザー承認後のみ実施する
- 注記（2026-03-10）: 構築対象リージョンは `ap-northeast-3` に変更済み。`7.1` の `ap-northeast-1` 実績は旧設定時の履歴として保持する。

## 1. 事前準備
- [x] 作業ディレクトリとファイル構成を確認する
- [x] 実行アカウント確認（`aws sts get-caller-identity`）
- [x] backend用S3 bucketを作成する（`iac-agent-trial-tfstate-apne1`）
- [x] backend用S3 bucketのversioning/encryption/public-access-blockを設定する
- [x] backend用DynamoDB tableを作成する（`iac-agent-trial-terraform-locks`）
- [x] backend設定ファイル `backend/dev.hcl` を準備する（`dev.hcl.example` から作成）
- [x] backend用S3/DynamoDBが事前作成済みであることを確認する

## 2. Terraformコード実装
### 2.1 envs/dev
- [x] `infra/envs/dev/main.tf` を作成（provider/backend/module呼び出し）
- [x] `infra/envs/dev/variables.tf` を作成
- [x] `infra/envs/dev/outputs.tf` を作成
- [x] `infra/envs/dev/terraform.tfvars.example` を作成

### 2.2 modules/network
- [x] `infra/modules/network/main.tf` を作成（VPC/Subnet/Route/VPC Endpoint）
- [x] `infra/modules/network/variables.tf` を作成
- [x] `infra/modules/network/outputs.tf` を作成

### 2.3 modules/egress_control
- [x] `infra/modules/egress_control/main.tf` を作成（Network Firewall/NAT/egress route）
- [x] `infra/modules/egress_control/variables.tf` を作成
- [x] `infra/modules/egress_control/outputs.tf` を作成

### 2.4 modules/kubernetes
- [x] `infra/modules/kubernetes/main.tf` を作成（EKS private endpoint / Auto Mode / GPU MNG）
- [x] `infra/modules/kubernetes/variables.tf` を作成
- [x] `infra/modules/kubernetes/outputs.tf` を作成

### 2.5 modules/operations
- [x] `infra/modules/operations/main.tf` を作成（bastion/SSM/Access Entry）
- [x] `infra/modules/operations/variables.tf` を作成
- [x] `infra/modules/operations/outputs.tf` を作成

### 2.6 test assets
- [x] `infra/tests/dockerhub-pull-test-job.yaml` を作成

## 3. 静的検証
- [x] `terraform init -backend-config=backend/dev.hcl` を実行
- [x] `terraform fmt -recursive` を実行
- [x] `terraform validate` を実行
- [x] `terraform plan -out=tfplan` を実行
- [x] plan内容をレビューし、意図しない変更がないことを確認
- [x] planに意図しない削除（`-`）および再作成（`-/+`）がないことを確認

## 4. 承認ゲート
- [x] `terraform apply` 実行前にユーザー承認を取得

## 5. 適用と動作検証（apply後）
- [x] Terraformを段階適用（module単位 `plan/apply`）で実行
- [x] EKS endpoint設定確認（`aws eks describe-cluster` で `endpointPublicAccess=false` / `endpointPrivateAccess=true`）
- [x] GPU Node Group設定確認（`aws eks describe-nodegroup` で `instanceType=g5.xlarge` / `desired=0`）
- [x] GPU taint設定確認（今回対象外: ユーザー指示により未実施）
- [x] bastionへSSM接続確認（`aws ssm start-session --target <instance-id>`）
- [x] bastion上で `kubectl get nodes -o wide` を確認
- [x] bastionの管理権限確認（`kubectl auth can-i '*' '*' --all-namespaces` が `yes`）
- [x] bastion上でテストJob適用（`kubectl apply -f infra/tests/dockerhub-pull-test-job.yaml`）
- [x] Job完了確認（`kubectl wait --for=condition=complete job/dockerhub-pull-test --timeout=180s`）
- [x] Jobログ確認（`kubectl logs job/dockerhub-pull-test` で `test-ok`）
- [x] VPC Endpoint作成確認（`aws ec2 describe-vpc-endpoints` で `ssm/ecr/sts/logs/s3` を確認）
- [x] bastion経路の許可通信確認（`curl -I --max-time 10 https://registry-1.docker.io`）
- [x] bastion経路の拒否通信確認（`curl -I --max-time 10 https://example.com` が失敗）
- [x] Pod経路の許可通信確認（テストPod/Jobから `https://registry-1.docker.io` へ到達できること）
- [x] Pod経路の拒否通信確認（テストPod/Jobから `https://example.com` が失敗すること）
- [x] bastion上の `aws eks update-kubeconfig` がタイムアウトしないことを確認（`com.amazonaws.ap-northeast-3.eks` VPCE追加後に再確認）

## 6. 最終確認
- [x] `terraform plan` 再実行で差分なしを確認
- [x] 実施した確認結果（成功/失敗、コマンド、リソースID）を本ファイルへ記録
- [x] docs反映漏れ有無を確認

## 7. 実行ログ（追記用）
### 7.1 静的検証ログ
- 実行アカウント: `arn:aws:iam::479410285901:user/codex`
- backend S3作成: `iac-agent-trial-tfstate-apne1`（versioning/encryption/public-block 設定済み）
- backend DynamoDB作成: `iac-agent-trial-terraform-locks`（`arn:aws:dynamodb:ap-northeast-1:479410285901:table/iac-agent-trial-terraform-locks` / ACTIVE）
- `terraform init`: backend `s3` 初期化成功（`backend/dev.hcl` 使用）
- `terraform validate`: `Success! The configuration is valid.`
- `terraform plan`: `Plan: 92 to add, 0 to change, 0 to destroy.`（`tfplan` 出力済み）
- 2026-03-10 backend S3作成（ap-northeast-3）: `iac-agent-trial-tfstate-apne3`（versioning/encryption/public-block 設定済み）
- 2026-03-10 backend DynamoDB作成（ap-northeast-3）: `iac-agent-trial-terraform-locks`（`arn:aws:dynamodb:ap-northeast-3:479410285901:table/iac-agent-trial-terraform-locks` / ACTIVE）
- 2026-03-10 `terraform init -reconfigure -backend-config=../../../backend/dev.hcl`: 成功（backend region=`ap-northeast-3`）
- 2026-03-10 `terraform validate`: `Success! The configuration is valid.`
- 2026-03-10 `terraform plan -out=tfplan`: `Plan: 92 to add, 0 to change, 0 to destroy.`
- 2026-03-10 `terraform plan -target=module.network -out=tfplan.network`: `Plan: 28 to add, 0 to change, 0 to destroy.`
- 2026-03-10 `terraform apply -auto-approve tfplan.network`: `Apply complete! Resources: 28 added, 0 changed, 0 destroyed.`
- 2026-03-10 `terraform plan -target=module.network -detailed-exitcode`: `No changes.`（exit code=`0`）
- 2026-03-10 `terraform plan -target=module.kubernetes -out=tfplan.kubernetes`: `Plan: 42 to add, 0 to change, 0 to destroy.`
- 2026-03-10 `terraform apply -auto-approve tfplan.kubernetes`: `Apply complete! Resources: 42 added, 0 changed, 0 destroyed.`
- 2026-03-10 `terraform plan -target=module.kubernetes -out=tfplan.kubernetes.system`: `Plan: 0 to add, 2 to change, 0 to destroy.`（Auto Mode node pool `general-purpose -> system`）
- 2026-03-10 `terraform apply -auto-approve tfplan.kubernetes.system`: `Apply complete! Resources: 0 added, 1 changed, 0 destroyed.`
- 2026-03-10 `terraform plan -target=module.kubernetes -detailed-exitcode`: `No changes.`（exit code=`0`）
- 2026-03-10 `terraform plan -target=module.kubernetes -out=tfplan.kubernetes.nodepools`: `Plan: 0 to add, 2 to change, 0 to destroy.`（Auto Mode node pools に `general-purpose` を追加）
- 2026-03-10 `terraform apply -auto-approve tfplan.kubernetes.nodepools`: `Apply complete! Resources: 0 added, 1 changed, 0 destroyed.`
- 2026-03-10 `terraform plan -target=module.kubernetes -detailed-exitcode`: `No changes.`（exit code=`0`）

### 7.2 動作検証ログ
- bastion instance id: `i-0885db8e13344755d`
- 2026-03-11 bastion SSM接続: `aws ssm start-session` は成功
- 2026-03-11 kubectl接続（bastion）:
  - `update-kubeconfig` と `kubectl get nodes` は一度復旧
  - その後、egress制御厳格化後に `aws eks ...` が `Read timeout on endpoint URL: https://eks.ap-northeast-3.amazonaws.com/...` で再発
  - `com.amazonaws.ap-northeast-3.eks` VPCE追加後に `aws eks update-kubeconfig` 成功（context更新確認）
  - 同確認時の `kubectl get nodes`: `No resources found`
- 2026-03-11 bastion管理権限確認:
  - `kubectl auth can-i '*' '*' --all-namespaces` -> `yes`
- 2026-03-11 test job結果:
  - `pod-exec-check` を使って再実施中
  - `pod-exec-check`（allow確認）: `curl -I https://registry-1.docker.io` で HTTPヘッダ取得、`allow-ok` 出力、Job `Complete`
  - `pod-exec-check-deny`（deny確認）: `curl -I --max-time 10 https://example.com` で timeout、`deny-ok` 出力、Job `Complete`
  - `dockerhub-pull-test`（busybox:1.36）: allowlistに `.r2.cloudflarestorage.com` 追加後、`test-ok` 出力で `Complete`
- 2026-03-11 許可通信確認（bastion）:
  - `curl -I --max-time 10 https://registry-1.docker.io` は応答あり（HTTPヘッダ取得、404）
- 2026-03-11 拒否通信確認（bastion）:
  - `curl -I --max-time 10 https://example.com` は失敗（TLS connect error/EOF）
- 2026-03-11 EKS Access Entry追加:
  - principal: `arn:aws:iam::479410285901:role/aws-reserved/sso.amazonaws.com/ap-northeast-1/AWSReservedSSO_AdministratorAccess_ce090a5cc15d7be8`
  - policy: `arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy`（scope=`cluster`）
  - `terraform plan -target=module.operations`: `Plan: 2 to add, 0 to change, 0 to destroy.`
  - `terraform apply -auto-approve tfplan.operations.add-sso-admin`: `Apply complete! Resources: 2 added, 0 changed, 0 destroyed.`
  - `aws eks list-associated-access-policies`: 対象principalに `AmazonEKSClusterAdminPolicy` 関連付けを確認

### 7.4 段階適用ログ（module単位）
- module: `network`
- VPC: `vpc-0e76d266f9037738e`（CIDR=`10.20.0.0/16`, DNS support=`true`, DNS hostnames=`true`）
- IGW: `igw-090e248afd4d13471`（attached=`available`）
- Subnets:
  - `subnet-085270a6d0197e537` (`private-app-a`, `ap-northeast-3a`, `10.20.0.0/19`)
  - `subnet-0188ad485358ce5c4` (`private-app-b`, `ap-northeast-3c`, `10.20.32.0/19`)
  - `subnet-02d97f904bfda1a0d` (`private-endpoint-a`, `ap-northeast-3a`, `10.20.64.0/24`)
  - `subnet-0fb74fdf65f82b687` (`firewall-a`, `ap-northeast-3a`, `10.20.65.0/24`)
  - `subnet-0855ca75cbb793021` (`public-nat-a`, `ap-northeast-3a`, `10.20.66.0/24`)
- VPC Endpoints:
  - Gateway: `com.amazonaws.ap-northeast-3.s3` (`vpce-0e78d91c07069f821`, `available`)
  - Interface: `eks` (`vpce-0cdee67610555e396`, `available`, `PrivateDnsEnabled=true`)
  - Interface: `ssm` (`vpce-0f17c47648a7a8a24`, `available`)
  - Interface: `ssmmessages` (`vpce-00b224440f173cac1`, `available`)
  - Interface: `ec2messages` (`vpce-0d9fad5da61da364a`, `available`)
  - Interface: `ecr.api` (`vpce-0866b4ef227046f4d`, `available`)
  - Interface: `ecr.dkr` (`vpce-028c2c6f5f83b965d`, `available`)
  - Interface: `logs` (`vpce-08130b546514201a0`, `available`)
  - Interface: `sts` (`vpce-02b796f9e9b0e0416`, `available`)

- module: `egress_control`
- 初回plan: `terraform plan -target=module.egress_control -out=tfplan.egress` -> `Plan: 13 to add, 0 to change, 0 to destroy.`
- 初回apply: `terraform apply -auto-approve tfplan.egress` で `aws_route_table_association.public_nat` が `Resource.AlreadyAssociated` で失敗（他リソースは作成）
- 原因: `public_nat` サブネットに対して `network` と `egress_control` が別々のルートテーブル関連付けを管理し競合
- 修正: `infra/modules/egress_control/main.tf` から `public_nat` 専用ルートテーブル/デフォルトルート/関連付けを削除し、network側の既存publicルートテーブルを利用する構成へ変更
- 収束apply: `terraform plan -target=module.egress_control -out=tfplan.egress.reconcile` -> `0 add, 0 change, 2 destroy` を適用し競合リソースを削除
- NAT Gateway: `nat-01e44bd7c805d3c01`（`available`）
- Firewall: `arn:aws:network-firewall:ap-northeast-3:479410285901:firewall/internal-k8s-poc-dev-egress-fw`
- Firewall endpoint: `vpce-005a890fca8eaca7b`（`READY`）
- ルート確認:
  - `private-a rtb-0642febc909d7efb1` default `0.0.0.0/0 -> vpce-005a890fca8eaca7b`
  - `private-b rtb-038b8ef1296c33bff` default `0.0.0.0/0 -> vpce-005a890fca8eaca7b`
  - `firewall rtb-0184fcfb333024a47` default `0.0.0.0/0 -> nat-01e44bd7c805d3c01`
  - `public rtb-010707222213636cb` default `0.0.0.0/0 -> igw-090e248afd4d13471`
- モジュール単体再plan: `terraform plan -target=module.egress_control -detailed-exitcode` -> `No changes`（exit code=`0`）
- 2026-03-11 egress制御の再調整:
  - strict order向けの `allowlist-rg-v2` / `fw-policy-v2` に更新
  - `stateful_default_actions = ["aws:drop_established"]` を適用
  - NAT戻り通信の対称化として、public RTに private CIDR向け firewall endpoint ルートを追加
    - `10.20.0.0/19 -> vpce-01506c9ec07bc4a09`
    - `10.20.32.0/19 -> vpce-01506c9ec07bc4a09`
  - 結果: bastion経路で allow/deny は期待どおりに改善
  - `terraform apply tfplan.egress.allow-r2`: `Apply complete! Resources: 0 added, 1 changed, 0 destroyed.`
  - allowlist更新: `.r2.cloudflarestorage.com` を追加
  - 追加後検証: `dockerhub-pull-test` が `test-ok` で完了

- module: `kubernetes`
- EKS Cluster: `internal-k8s-poc-dev-eks`（`ACTIVE` / version=`1.31`）
- API endpoint設定:
  - `endpointPublicAccess=false`
  - `endpointPrivateAccess=true`
- Auto Mode compute config:
  - `enabled=true`
  - `nodePools=["general-purpose","system"]`
- Control plane logging:
  - `logging.clusterLogging.enabled=false`（`api/audit/authenticator/controllerManager/scheduler` 全体が無効）
- GPU Managed Node Group:
  - name=`gpu`, status=`ACTIVE`
  - instance type=`g5.xlarge`
  - scaling=`min=0, desired=0, max=1`
  - taint=`nvidia.com/gpu=true:NO_SCHEDULE`
- モジュール単体再plan: `terraform plan -target=module.kubernetes -detailed-exitcode` -> `No changes`（exit code=`0`）

- module: `operations`
- EKS Access Entry:
  - bastion role に `AmazonEKSClusterAdminPolicy` を関連付け済み
  - 追加で SSO管理者ロールに `AmazonEKSClusterAdminPolicy` を関連付け済み
  - `terraform plan -target=module.operations`: `Plan: 2 to add, 0 to change, 0 to destroy.`
  - `terraform apply -auto-approve tfplan.operations.add-sso-admin`: `Apply complete! Resources: 2 added, 0 changed, 0 destroyed.`

### 7.3 最終確認ログ
- 冪等性確認（terraform plan差分なし）:
  - 2026-03-11 `terraform -chdir=infra/envs/dev plan -detailed-exitcode` -> `No changes.`（exit code=`0`）
- docs反映確認:
  - 2026-03-11 変更影響を確認し、`docs/` の更新は不要（本作業は allowlist/FQDN運用値の調整のため）
