variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "project" {
  type    = string
  default = "demo-app"
}

variable "instance_type" {
  type    = string
  default = "t3.medium" # Jenkins + Docker builds need ~4 GB RAM
}

variable "jenkins_allowed_cidrs" {
  type        = list(string)
  description = "CIDRs allowed to reach Jenkins UI on :8080. Use your public IP, e.g. [\"203.0.113.10/32\"]. Do NOT use 0.0.0.0/0."
}

variable "attach_admin_policy" {
  type        = bool
  default     = false
  description = "Give the Jenkins role AdministratorAccess so it can run the Terraform infra pipeline. Convenient for a lab; scope it down for real use."
}
