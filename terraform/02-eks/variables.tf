variable "region" {
  type    = string
  default = "ap-southeast-2"
}

variable "project" {
  type    = string
  default = "demo-app"
}

variable "cluster_name" {
  type    = string
  default = "demo-eks"
}

variable "cluster_version" {
  type    = string
  default = "1.30"
}

variable "node_instance_types" {
  type    = list(string)
  default = ["t3.medium"]
}

variable "node_desired_size" {
  type    = number
  default = 2
}

variable "jenkins_role_arn" {
  type        = string
  default     = ""
  description = "IAM role ARN of the Jenkins EC2 (output of stack 01). Grants it cluster-admin via an EKS access entry so pipelines can helm deploy."
}
