# ECS Cluster
resource "aws_ecs_cluster" "self_route_cluster" {
  name = "self-route-cluster"
}

# IAM Role for ECS Tasks
resource "aws_iam_role" "ecs_task_execution_role" {
  name = "self-route-ecs-task-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# Task Definition
resource "aws_ecs_task_definition" "osrm_task" {
  family                   = "osrm-task"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = 1024 # 1 vCPU
  memory                   = 3072 # 3GB
  execution_role_arn       = aws_iam_role.ecs_task_execution_role.arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([{
    name      = "osrm"
    image     = "${aws_ecr_repository.osrm.repository_url}:latest"
    cpu       = 1024
    memory    = 3072
    essential = true
    portMappings = [{
      containerPort = 5000
      hostPort      = 5000
      protocol      = "tcp"
      appProtocol   = "http"
      name          = "osrm-container-5000-tcp"
    }]
    # entrypoint.sh creates this file once the map is processed and served,
    # which takes minutes (300 seconds is the longest startPeriod ECS allows)
    healthCheck = {
      command     = ["CMD-SHELL", "test -f /tmp/osrm-ready"]
      interval    = 30
      timeout     = 5
      retries     = 10
      startPeriod = 300
    }
  }])
}

# ECS Service
resource "aws_ecs_service" "osrm_service" {
  name            = "osrm-service"
  cluster         = aws_ecs_cluster.self_route_cluster.id
  task_definition = aws_ecs_task_definition.osrm_task.arn
  desired_count   = 2
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = aws_subnet.public[*].id
    security_groups  = [aws_security_group.osrm_security_group.id]
    assign_public_ip = true
  }
} 