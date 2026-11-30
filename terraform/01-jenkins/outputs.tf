output "jenkins_url" {
  value = "http://${aws_eip.jenkins.public_ip}:8080"
}

output "jenkins_instance_id" {
  value = aws_instance.jenkins.id
}

output "jenkins_role_arn" {
  description = "Pass this to stack 02-eks as jenkins_role_arn so Jenkins gets cluster access"
  value       = aws_iam_role.jenkins.arn
}

output "ecr_repository_urls" {
  value = { for k, v in aws_ecr_repository.app : k => v.repository_url }
}

output "get_initial_admin_password" {
  value = "aws ssm start-session --target ${aws_instance.jenkins.id} --region ${var.region}   # then: sudo cat /var/lib/jenkins/secrets/initialAdminPassword"
}
