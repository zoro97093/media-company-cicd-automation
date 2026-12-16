
variable "aws_region" {
  description = "AWS region for the Media Company CI/CD infrastructure"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Project name used for AWS resource naming"
  type        = string
  default     = "media-cicd"
}

variable "environments" {
  description = "Deployment environments"
  type        = list(string)
  default     = ["dev", "stage", "prod"]
}

variable "catalogue_image" {
  description = "Catalogue service Docker image in Amazon ECR"
  type        = string
  default     = "008469330837.dkr.ecr.ap-south-1.amazonaws.com/media-catalogue:build-4"
}

variable "metadata_image" {
  description = "Metadata service Docker image in Amazon ECR"
  type        = string
  default     = "008469330837.dkr.ecr.ap-south-1.amazonaws.com/media-metadata:build-4"
}

variable "container_cpu" {
  description = "Fargate task CPU units"
  type        = number
  default     = 256
}

variable "container_memory" {
  description = "Fargate task memory in MiB"
  type        = number
  default     = 512
}
