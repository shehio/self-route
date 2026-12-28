# Self-Route

Self-hosted routing service built on [OSRM](https://project-osrm.org/) (Open Source Routing Machine), with Terraform infrastructure for running it on AWS ECS.

The Docker image downloads an OpenStreetMap extract from Geofabrik at container startup (Massachusetts by default, configurable via `OSRM_PBF_URL`), preprocesses it with the OSRM toolchain, and serves the routing HTTP API on port 5000.

## Running Locally

To run the service locally:

```bash
./run-local.sh
```

This will build and run the Docker container, making the service available at:
```
http://localhost:5001/route/v1/driving/{lon},{lat};{lon},{lat}
```

For example (Boston to Cambridge):
```
http://localhost:5001/route/v1/driving/-71.0589,42.3601;-71.0937,42.3601
```

## Running on AWS
### Prerequisites

- AWS CLI configured with appropriate credentials
- Terraform
- Docker

### Environment Setup

Export your AWS account ID (used by `push_image_to_ecr.sh`):
```bash
export AWS_ACCOUNT_ID=your-aws-account-id-here
```

### Infrastructure Components

#### Terraform Configuration

The infrastructure is managed using Terraform and is organized into several files:

- `provider.tf`: AWS provider configuration
- `vpc.tf`: VPC, subnets, internet gateway, and route tables
- `security.tf`: Security group configurations
- `ecs.tf`: ECS cluster, task definitions, and services
- `ecr.tf`: ECR repository and lifecycle policy
- `variables.tf`: Input variables for the infrastructure
- `outputs.tf`: Output values from the infrastructure

#### Key Resources

1. **VPC and Networking**
   - VPC with CIDR block 10.0.0.0/16
   - 2 public subnets (10.0.1.0/24, 10.0.2.0/24)
   - 2 private subnets (10.0.3.0/24, 10.0.4.0/24), unused and with no internet access
   - Internet Gateway for public internet access
   - Route tables for public and private subnets
   - Network ACLs for both public and private subnets

2. **Security**
   - Security group allowing the routing API port (5000) from `allowed_cidr` only
   - IAM task execution role for ECS

3. **Container Registry**
   - ECR repository for storing Docker images, with a lifecycle policy that keeps the last 5 images

4. **Container Orchestration**
   - ECS cluster for running containers
   - Fargate task definition that runs the `osrm:latest` image from ECR
   - ECS service for managing task deployment, in the public subnets

### Deployment Process

1. **Initialize Terraform**
```bash
cd terraform
terraform init
```

2. **Plan the Infrastructure**
```bash
terraform plan
```

3. **Apply the Infrastructure**
```bash
terraform apply
```

`plan`, `apply`, and `destroy` ask for `allowed_cidr`, the address range that may call the routing API (your own IP as `x.x.x.x/32`). To set it once, put `allowed_cidr = "x.x.x.x/32"` in `terraform/terraform.tfvars`, which git ignores.

4. **Build and Push Docker Image** (from the repository root, with `AWS_ACCOUNT_ID` exported)
```bash
./push_image_to_ecr.sh
```

The ECS tasks can't start until this first push, then ECS retries them on its own. After later pushes, roll the service onto the new image:
```bash
aws ecs update-service --region us-east-1 --cluster self-route-cluster --service osrm-service --force-new-deployment
```

Each task downloads and processes the map before it serves requests, so expect several minutes. Call it on the task's public IP, port 5000.

### Resource Dependencies

Terraform automatically determines the order of resource creation based on dependencies:

1. VPC and networking resources
2. Security groups and IAM roles
3. ECR repository
4. ECS cluster and task definition
5. ECS service (Fargate — no EC2 instances to manage)

### Outputs

The infrastructure provides several useful outputs:

- VPC ID and subnet IDs
- ECS cluster name and ARN
- ECS service name
- Task definition details
- ECR repository URL and ARN

### Maintenance

- The ECR lifecycle policy keeps the last 5 images, tagged or not
- The ECS service ensures the desired number of Fargate tasks are running
- The two Fargate tasks and their public IPs incur an hourly charge while the infrastructure is up

### Security Considerations

- The routing API has no authentication or TLS, so keep `allowed_cidr` narrow, or put a load balancer with TLS in front of it
- The private subnets have no route to the internet; add a NAT gateway or VPC endpoints before placing workloads there
- Consider using AWS Secrets Manager for sensitive data
- Review and update IAM roles with least privilege principles

### Cleanup

To destroy the infrastructure:

```bash
cd terraform
terraform destroy
```

Note: This will remove all resources created by Terraform. Make sure to backup any important data first. 