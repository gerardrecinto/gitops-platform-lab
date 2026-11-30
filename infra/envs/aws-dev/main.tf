provider "aws" {
  region = var.region

  default_tags {
    tags = {
      project     = "gitops-platform-lab"
      environment = "aws-dev"
      managed_by  = "opentofu"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, 3)
}

module "network" {
  source = "../../modules/aws/network"

  name         = var.name
  cluster_name = var.name
  azs          = local.azs
}

module "eks" {
  source = "../../modules/aws/eks"

  name                = var.name
  kubernetes_version  = var.kubernetes_version
  private_subnet_ids  = module.network.private_subnet_ids
  public_access_cidrs = var.api_allowed_cidrs
}

module "backup_store" {
  source = "../../modules/aws/backup-store"

  bucket_name       = var.backup_bucket_name
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider_url = module.eks.oidc_provider_url
  force_destroy     = var.lab_teardown
}

# Optional ECS Fargate service pulling from ECR. Off until an image exists in the repository.
module "ecr" {
  source = "../../modules/aws/ecr"

  name                = "${var.name}-edge"
  pull_principal_arns = var.edge_image == null ? [] : [module.edge[0].execution_role_arn]
  force_delete        = var.lab_teardown
}

module "edge" {
  count  = var.edge_image == null ? 0 : 1
  source = "../../modules/aws/ecs-service"

  name               = "${var.name}-edge"
  vpc_id             = module.network.vpc_id
  private_subnet_ids = module.network.private_subnet_ids
  image              = var.edge_image
  ingress_cidrs      = [module.network.vpc_cidr]
}
