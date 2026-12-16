
# --------------------------------------------------
# DATA SOURCES AND LOCAL CONFIGURATION
# --------------------------------------------------

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  availability_zones = slice(
    data.aws_availability_zones.available.names,
    0,
    2
  )

  services = {
    catalogue = {
      image = var.catalogue_image
      port  = 5000
    }

    metadata = {
      image = var.metadata_image
      port  = 5001
    }
  }

  deployments = {
    for item in flatten([
      for environment in var.environments : [
        for service_name, service in local.services : {
          key         = "${environment}-${service_name}"
          environment = environment
          name        = service_name
          image       = service.image
          port        = service.port
        }
      ]
    ]) : item.key => item
  }
}

# --------------------------------------------------
# VPC AND NETWORKING
# --------------------------------------------------

resource "aws_vpc" "main" {
  cidr_block           = "10.20.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}

resource "aws_subnet" "public" {
  for_each = {
    for index, az in local.availability_zones : az => index
  }

  vpc_id                  = aws_vpc.main.id
  availability_zone       = each.key
  cidr_block              = cidrsubnet("10.20.0.0/16", 8, each.value)
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-public-${each.value + 1}"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# --------------------------------------------------
# SECURITY GROUP
# --------------------------------------------------

resource "aws_security_group" "ecs" {
  name        = "${var.project_name}-ecs-sg"
  description = "Restricted network access for media microservices"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "Catalogue service - restricted administrator IP"
    from_port   = 5000
    to_port     = 5000
    protocol    = "tcp"
    cidr_blocks = ["103.197.74.213/32"]
  }

  ingress {
    description = "Metadata service - restricted administrator IP"
    from_port   = 5001
    to_port     = 5001
    protocol    = "tcp"
    cidr_blocks = ["103.197.74.213/32"]
  }

  egress {
    description = "Allow outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-ecs-sg"
  }
}

# --------------------------------------------------
# IAM ROLE FOR ECS TASK EXECUTION
# --------------------------------------------------

resource "aws_iam_role" "ecs_execution" {
  name = "media-cicd-ecs-task-execution"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_execution" {
  role = aws_iam_role.ecs_execution.name

  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# --------------------------------------------------
# CLOUDWATCH LOG GROUPS
# --------------------------------------------------

resource "aws_cloudwatch_log_group" "service" {
  for_each = local.deployments

  name              = "/ecs/${var.project_name}/${each.key}"
  retention_in_days = 7
}

# --------------------------------------------------
# ECS CLUSTERS
# --------------------------------------------------

resource "aws_ecs_cluster" "environment" {
  for_each = toset(var.environments)

  name = "${var.project_name}-${each.value}"

  tags = {
    Environment = each.value
    Project     = var.project_name
  }
}

# --------------------------------------------------
# ECS FARGATE TASK DEFINITIONS
# --------------------------------------------------

resource "aws_ecs_task_definition" "service" {
  for_each = local.deployments

  family                   = "${var.project_name}-${each.key}"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.container_cpu
  memory                   = var.container_memory

  execution_role_arn = aws_iam_role.ecs_execution.arn

  container_definitions = jsonencode([
    {
      name      = each.value.name
      image     = each.value.image
      essential = true

      portMappings = [{
        containerPort = each.value.port
        hostPort      = each.value.port
        protocol      = "tcp"
      }]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.service[each.key].name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "ecs"
        }
      }
    }
  ])

  tags = {
    Environment = each.value.environment
    Service     = each.value.name
  }
}

# --------------------------------------------------
# ECS FARGATE SERVICES
# --------------------------------------------------

resource "aws_ecs_service" "service" {
  for_each = local.deployments

  name            = "${var.project_name}-${each.key}"
  cluster         = aws_ecs_cluster.environment[each.value.environment].id
  task_definition = aws_ecs_task_definition.service[each.key].arn

  desired_count                      = 1
  launch_type                        = "FARGATE"
  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets = [
      for subnet in aws_subnet.public : subnet.id
    ]

    security_groups  = [aws_security_group.ecs.id]
    assign_public_ip = true
  }

  tags = {
    Environment = each.value.environment
    Service     = each.value.name
  }

  depends_on = [
    aws_iam_role_policy_attachment.ecs_execution,
    aws_route_table_association.public
  ]
}
