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
- `vpc.tf`: VPC, subnets, internet gateway, NAT gateway, and route tables
- `security.tf`: Security group configurations
- `ecs.tf`: ECS cluster, task definitions, and services
- `ecr.tf`: ECR repository and lifecycle policy
- `variables.tf`: Input variables for the infrastructure
- `outputs.tf`: Output values from the infrastructure

#### Key Resources

1. **VPC and Networking**
   - VPC with CIDR block 10.0.0.0/16
   - 2 public subnets (10.0.1.0/24, 10.0.2.0/24)
   - 2 private subnets (10.0.3.0/24, 10.0.4.0/24)
   - Internet Gateway for public internet access
   - NAT Gateway for private subnet internet access
   - Route tables for public and private subnets
   - Network ACLs for both public and private subnets

2. **Security**
   - Security group allowing all TCP traffic (for development purposes)
   - IAM task execution role for ECS

3. **Container Registry**
   - ECR repository for storing Docker images, with a lifecycle policy that expires `v`-prefixed image tags beyond the last 5

4. **Container Orchestration**
   - ECS cluster for running containers
   - Fargate task definition (currently runs a placeholder `nginx` image, not the OSRM image from ECR)
   - ECS service for managing task deployment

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

4. **Build and Push Docker Image** (from the repository root, with `AWS_ACCOUNT_ID` exported)
```bash
./push_image_to_ecr.sh
```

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

- The ECR lifecycle policy expires `v`-prefixed image tags beyond the last 5 (images tagged `latest` are not affected)
- The ECS service ensures the desired number of Fargate tasks are running
- The NAT Gateway and its Elastic IP incur an hourly charge while the infrastructure is up

### Security Considerations

- The current security group allows all inbound TCP traffic from anywhere (for development)
- In production, you should restrict the security group to specific ports and sources
- The private network ACL has no allow rules, so it denies all traffic to/from the private subnets; add rules before placing workloads there
- Consider using AWS Secrets Manager for sensitive data
- Review and update IAM roles with least privilege principles

### Cleanup

To destroy the infrastructure:

```bash
cd terraform
terraform destroy
```

Note: This will remove all resources created by Terraform. Make sure to backup any important data first. 