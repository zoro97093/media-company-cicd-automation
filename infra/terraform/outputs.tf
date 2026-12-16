
output "vpc_id" {
  description = "ID of the project VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = [for subnet in aws_subnet.public : subnet.id]
}

output "ecs_cluster_names" {
  description = "Names of the ECS environment clusters"
  value = {
    for environment, cluster in aws_ecs_cluster.environment :
    environment => cluster.name
  }
}

output "ecs_service_names" {
  description = "Names of all ECS Fargate services"
  value = {
    for key, service in aws_ecs_service.service :
    key => service.name
  }
}

output "ecs_execution_role_arn" {
  description = "ECS task execution role ARN"
  value       = aws_iam_role.ecs_execution.arn
}
