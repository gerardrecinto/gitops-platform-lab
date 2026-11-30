# gitops-platform-lab

A small Kubernetes platform managed by Flux: a Postgres database with backup and restore, a service on top of it, metrics and alerts, and OpenTofu for the AWS side. It runs on a laptop with kind and needs no cloud account.

This is a lab. It has not run in production and I do not present it as production experience. The checks I actually ran are listed under [What was tested](#what-was-tested), and what I did not run is listed under [Not tested](#not-tested).

## What is in it

```mermaid
flowchart LR
  git[(Git repo)] -->|pulled| flux[Flux controllers]
  flux --> c[1 infra-controllers<br/>CloudNativePG, Prometheus stack]
  c --> cf[2 infra-configs<br/>alert rules, dashboard,<br/>object store or StorageClass]
  cf --> a[3 apps<br/>orders-api + orders-db]
  a --> db[(Postgres primary + replica)]
  db -->|WAL + base backups| s3[(S3 on AWS,<br/>S3-compatible store on kind)]
  prom[Prometheus] -->|scrapes| db
  tofu[OpenTofu] -.->|VPC, EKS, S3 bucket, IAM role| aws[AWS]
  aws -.->|cluster runs Flux| flux
```

| Path | What |
|---|---|
| `infra/modules/aws/network` | VPC, public and private subnets across AZs, NAT, S3 gateway endpoint, default security group with no rules |
| `infra/modules/aws/eks` | EKS with encrypted secrets (KMS), API-mode access entries, IRSA provider, managed nodes with IMDSv2 only, EBS CSI driver |
| `infra/modules/aws/backup-store` | Private, versioned, KMS-encrypted S3 bucket, TLS-only policy, and one IAM role that only the database service accounts can assume |
| `infra/modules/aws/ecr` | ECR repository: immutable tags, scan on push, KMS encryption, lifecycle rules, pull-only repository policy |
| `infra/modules/aws/ecs-service` | ECS Fargate service: Container Insights, separate execution and task roles, private subnets, read-only root filesystem, awslogs, deployment circuit breaker with rollback, CPU target-tracking autoscaling. Rejects `:latest` and untagged images |
| `infra/envs/aws-dev` | Wires the modules together. `tofu output flux_vars` feeds Flux. The ECS service stays off until you set `edge_image` |
| `clusters/{local,aws-dev}` | Flux `GitRepository` plus three `Kustomization`s with `dependsOn`, `prune` and `wait` |
| `infrastructure/controllers` | `HelmRelease`s for CloudNativePG and kube-prometheus-stack, pinned chart versions |
| `infrastructure/configs` | Alert rules, a Grafana dashboard, and the local object store or the AWS StorageClass |
| `apps/` | `orders-db` (CloudNativePG, 2 instances) and `orders-api` (PostgREST), with probes, limits, restricted pod security, PodDisruptionBudget, NetworkPolicy and a daily backup |
| `recovery/` | A restore-to-new-cluster manifest per environment, applied by hand and not synced |
| `docs/runbooks` | Instance down, replication lag, backup failing, restore |

Each environment is a Kustomize overlay on a shared base. The base has no cloud details; overlays add them.

## Run it

You need Docker, `kind`, `kubectl`, `flux` (2.10) and `curl`. Allow about 10 minutes and 6 GB of memory for Docker.

```bash
git clone https://github.com/gerardrecinto/gitops-platform-lab && cd gitops-platform-lab
scripts/local-up.sh --oci     # Flux reads this working tree from a local registry
scripts/test.sh               # 9 assertions
scripts/restore-test.sh       # backup, restore into a new cluster, compare rows
kind delete cluster --name platform-lab
```

`--oci` lets you test changes you have not pushed. Without it, Flux pulls `main` from GitHub, which is the same path the AWS cluster uses.

Offline checks, no cluster:

```bash
scripts/validate.sh                                  # render 11 overlays + schema check (kubeconform)
for d in infra/modules/aws/* ; do (cd $d && tofu init -backend=false && tofu test); done
tofu fmt -check -recursive infra && tflint --recursive && trivy config infra
```

## On AWS

Not applied by me. The modules are validated and unit-tested with mocked providers only.

```bash
cd infra/envs/aws-dev
cp terraform.tfvars.example terraform.tfvars   # set a unique backup_bucket_name
cp backend.tf.example backend.tf               # remote state, any S3-compatible backend
tofu init && tofu plan
```

After an apply: `flux bootstrap github --owner=<you> --repository=gitops-platform-lab --path=clusters/aws-dev`, then create the `platform-vars` ConfigMap from `tofu output flux_vars` and a `grafana-admin` Secret. Neither belongs in Git. Costs money: EKS, NAT gateway and instances.

## Decisions and trade-offs

- **CloudNativePG, not RDS.** It keeps the database layer the same on any Kubernetes and gives backup, failover and metrics through one CRD. The cost is that I run Postgres myself. On AWS, RDS is the lower-effort choice for most teams. My [postgres-ops](https://github.com/gerardrecinto/postgres-ops) repo covers the RDS side.
- **Cloud details stop at the overlay.** The base manifests know nothing about AWS. An AWS overlay adds an IRSA annotation and an S3 target; the local one adds an in-cluster S3-compatible store. Another cloud means a new overlay and a new `infra/modules/<cloud>` that outputs a cluster, an OIDC trust, and a bucket with an identity that can write to it. I have only built AWS and the local path.
- **ECS and Kubernetes side by side.** The edge service shows the ECS path (ECR image, Fargate, rollback on a bad deploy) next to the Kubernetes path. In a real estate you would pick one per workload, not run both for the same service.
- **Flux over a push pipeline.** CI never holds cluster credentials. The cost is one more system in the cluster and that failures show up in Flux status, not in the CI run.
- **In-tree barman backups.** CloudNativePG prints a warning that the built-in `barmanObjectStore` is removed in 1.32.0. It works in 1.30 and needs no cert-manager. Moving to the Barman Cloud plugin is required before upgrading past 1.31.
- **OpenTofu with `tofu test` and mocked providers.** Fast and free, but it proves the plan shape and guardrails, not that AWS accepts the resources.

## What was tested

Run on 2026-11-30 on one laptop (macOS, Docker Desktop with 4 CPUs and 7.6 GB, kind v0.32, Flux 2.10.1, OpenTofu 1.13.10).

| Check | Result |
|---|---|
| `scripts/validate.sh`: render 11 overlays, kubeconform strict with CRD schemas | 55 resources valid, 0 invalid, 0 skipped |
| `tofu fmt`, `validate` on 5 modules and `aws-dev` | pass |
| `tofu test` (mocked AWS provider): network 4, eks 4, backup-store 3, ecr 3, ecs-service 4 | 18 of 18 pass |
| `tflint --recursive`, `trivy config` (HIGH, CRITICAL) on `infra/` and `apps/` | no findings |
| `scripts/local-up.sh --oci` on kind: Flux installs CloudNativePG and kube-prometheus-stack, then configs, then apps, in order | all three Kustomizations Ready |
| `scripts/test.sh` | 9 of 9 pass: ordering, 2 ready instances, API write and read through Postgres, alert rule loaded, Postgres metrics scraped, dashboard loaded in Grafana, cross-namespace connection blocked, deleted PDB restored by Flux, primary killed and replaced with the API still serving |
| `scripts/restore-test.sh` | pass: backup, a later write, restore into a new cluster, both rows present. About 60 seconds on a tiny database |

Problems found while running it, now fixed in the repo: Grafana was OOM-killed at a 256 Mi limit (now 640 Mi), and the default-deny policy blocked the operator from the restore target until the policy allowed `orders-db-restored`.

## Not tested

- Nothing was applied to AWS. `tofu plan` was not run against a real account; the EKS, IAM and S3 behavior is checked only by mocked unit tests, `validate`, tflint and trivy.
- Flux pulling from GitHub (`local-up.sh` without `--oci`) and the GitHub Actions workflow have not run yet. Only the OCI path ran locally.
- ECR and ECS: unit tests and static checks only. No image was pushed and no task was started.
- The `aws-dev` Flux overlay renders and passes schema checks, but never ran on a cluster. IRSA backups to real S3 are untested.
- Restore time at real data sizes, point-in-time recovery to a chosen timestamp, and cross-region backups.
- Alert delivery. Rules load and the expressions evaluate; Alertmanager is off locally and not wired to anything on AWS.

## Limits

- The API has no authentication. Anyone who can reach it can insert orders. A real service needs JWT or a gateway in front.
- The local object store credentials are public placeholders and its volume is an emptyDir.
- One region, one cluster per environment, no multi-cluster, no cost controls, no secrets manager integration (External Secrets or SOPS would be next).
- Images are pinned by tag, not digest.

MIT licensed.
