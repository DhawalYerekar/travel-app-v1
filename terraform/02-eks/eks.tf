locals {
  # Only create the Jenkins access entry when its role ARN is supplied
  jenkins_access_entries = {
    for k, arn in { jenkins = var.jenkins_role_arn } : k => {
      principal_arn = arn
      policy_associations = {
        admin = {
          policy_arn   = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = { type = "cluster" }
        }
      }
    } if arn != ""
  }
}

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.0"

  cluster_name    = var.cluster_name
  cluster_version = var.cluster_version

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  cluster_endpoint_public_access = true # restrict with cluster_endpoint_public_access_cidrs in real environments

  # Whoever runs terraform apply gets cluster-admin; Jenkins is added explicitly below
  enable_cluster_creator_admin_permissions = true
  access_entries                           = local.jenkins_access_entries

  cluster_addons = {
    coredns    = { most_recent = true }
    kube-proxy = { most_recent = true }
    vpc-cni    = { most_recent = true }
  }

  eks_managed_node_groups = {
    default = {
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = var.node_instance_types
      min_size       = 1
      max_size       = 3
      desired_size   = var.node_desired_size
    }
  }
}
