# ECS Deployment with CI/CD Pipeline - Deployment Guide

## Overview

This CloudFormation template creates a complete, production-ready infrastructure for deploying your ECS application with a fully automated CI/CD pipeline. The template includes:

- **VPC & Networking**: Custom VPC with public/private subnets across 2 AZs
- **Security**: Security groups, IAM roles, and NAT gateway for private resources
- **ECS**: Fargate cluster with backend and frontend services using Service Connect
- **ALB**: Application Load Balancer with health checks
- **ECR**: Private image repositories for backend and frontend
- **CI/CD**: CodePipeline triggered on GitHub push with CodeBuild for building Docker images

## Architecture

```
GitHub (Source) 
    ↓
CodePipeline (Orchestration)
    ↓
CodeBuild (Backend & Frontend Build)
    ↓
ECR (Push Docker Images)
    ↓
ECS (Deploy to Fargate)
    ↓
ALB (Route Traffic)
    ↓
Frontend (Nginx on port 80)
Backend (Rails on port 3000)
```

## Prerequisites

1. **AWS Account** with appropriate permissions
2. **GitHub Account** with repository access
3. **GitHub Personal Access Token** for CodePipeline authentication
4. **AWS CLI** configured on your local machine
5. **Docker** installed locally (for testing)

## Setup Instructions

### Step 1: Generate GitHub Token

1. Go to GitHub → Settings → Developer settings → Personal access tokens
2. Click "Generate new token"
3. Select scopes: `repo` (full control of private repositories)
4. Copy the token (you'll need this during deployment)

### Step 2: Create S3 Bucket for CloudFormation (Optional)

If deploying from CLI, you may want to upload the template to S3:

```bash
aws s3 cp cloudformation-ecs-cicd.yaml s3://my-bucket/cloudformation-ecs-cicd.yaml
```

### Step 3: Deploy the CloudFormation Stack

#### Option A: Using AWS Console

1. Go to CloudFormation → Create Stack
2. Upload `cloudformation-ecs-cicd.yaml`
3. Fill in parameters:
   - **GitHubToken**: Your GitHub personal access token
   - **GitHubOwner**: Your GitHub username
   - **GitHubRepo**: Your repository name (e.g., `ecs-service`)
   - **GitHubBranch**: Branch to deploy from (default: `main`)
   - **EnvironmentName**: Environment name (default: `production`)
   - **BackendDesiredCount**: Number of backend tasks (default: 2)
   - **FrontendDesiredCount**: Number of frontend tasks (default: 2)
4. Click Next and Create Stack

#### Option B: Using AWS CLI

```bash
aws cloudformation create-stack \
  --stack-name ecs-app-stack \
  --template-body file://cloudformation-ecs-cicd.yaml \
  --parameters \
    ParameterKey=GitHubToken,ParameterValue=YOUR_TOKEN \
    ParameterKey=GitHubOwner,ParameterValue=YOUR_GITHUB_USERNAME \
    ParameterKey=GitHubRepo,ParameterValue=ecs-service \
    ParameterKey=EnvironmentName,ParameterValue=production \
  --capabilities CAPABILITY_IAM
```

### Step 4: Wait for Stack Creation

Stack creation typically takes 5-10 minutes. Monitor progress:

```bash
aws cloudformation describe-stacks --stack-name ecs-app-stack --query 'Stacks[0].StackStatus'
```

Watch for `CREATE_COMPLETE` status.

### Step 5: Get Outputs

Once the stack is created, retrieve the outputs:

```bash
aws cloudformation describe-stacks \
  --stack-name ecs-app-stack \
  --query 'Stacks[0].Outputs'
```

Key outputs:
- **ALBEndpoint**: Your application URL
- **ECRBackendRepository**: ECR image URI for backend
- **ECRFrontendRepository**: ECR image URI for frontend
- **PipelineUrl**: Direct link to CodePipeline

### Step 6: Verify Pipeline

1. Go to CodePipeline console
2. Your pipeline should be listed as `production-pipeline`
3. The first run will trigger when you push to GitHub

## First Deployment

To trigger the first pipeline run:

```bash
# Make a commit to trigger the pipeline
git push origin main
```

The pipeline will:
1. **Source**: Clone from GitHub
2. **Build**: Build Docker images for backend and frontend in parallel
3. **Deploy**: Deploy both services to ECS simultaneously

Monitor progress in the CodePipeline console.

## Accessing Your Application

Once deployment completes (check ALB target health):

```bash
# Get ALB endpoint
aws cloudformation describe-stacks \
  --stack-name ecs-app-stack \
  --query 'Stacks[0].Outputs[?OutputKey==`ALBEndpoint`].OutputValue' \
  --output text
```

Visit: `http://YOUR_ALB_ENDPOINT`

## Service Communication

The frontend and backend communicate via AWS Service Connect:
- Frontend resolves backend at: `http://backend:3000`
- Service discovery is fully managed by AWS

## Monitoring

### CloudWatch Logs

```bash
# View frontend logs
aws logs tail /ecs/production --follow --filter-pattern="frontend"

# View backend logs
aws logs tail /ecs/production --follow --filter-pattern="backend"
```

### ECS Services

```bash
# Check service status
aws ecs describe-services \
  --cluster production-cluster \
  --services production-backend-service production-frontend-service

# View tasks
aws ecs list-tasks --cluster production-cluster
```

## Scaling

### Manual Scaling

```bash
# Scale backend to 4 tasks
aws ecs update-service \
  --cluster production-cluster \
  --service production-backend-service \
  --desired-count 4
```

### Auto Scaling (Optional)

Add to the template if needed:

```yaml
BackendAutoScalingTarget:
  Type: AWS::ApplicationAutoScaling::ScalableTarget
  Properties:
    MaxCapacity: 4
    MinCapacity: 2
    ResourceId: !Sub 'service/${ECSCluster}/${BackendService.Name}'
    RoleARN: !Sub 'arn:aws:iam::${AWS::AccountId}:role/aws-service-role/ecs.application-autoscaling.amazonaws.com/AWSServiceRoleForApplicationAutoScaling_ECSService'
    ScalableDimension: ecs:service:DesiredCount
    ServiceNamespace: ecs
```

## Making Changes

### Code Changes

1. Modify your code (backend/app.rb or frontend files)
2. Push to GitHub:
```bash
git add .
git commit -m "Update backend"
git push origin main
```
3. Pipeline automatically triggers and deploys the updated image

### Configuration Changes

Update parameters:

```bash
aws cloudformation update-stack \
  --stack-name ecs-app-stack \
  --use-previous-template \
  --parameters \
    ParameterKey=BackendDesiredCount,ParameterValue=3 \
    ParameterKey=UsePreviousValue,ParameterValue=true
```

## Cleanup

To delete all resources:

```bash
aws cloudformation delete-stack --stack-name ecs-app-stack
```

**Warning**: This will delete all resources including ECR repositories and S3 artifacts.

## Troubleshooting

### Pipeline Fails at Source Stage

- Check GitHub token is valid and has `repo` scope
- Verify repository name and owner are correct
- Ensure branch exists and has the Dockerfile

### Build Fails

- Check CodeBuild logs: CodePipeline → Build stage → Details
- Verify Dockerfile is in the correct directory
- Ensure no secrets are hardcoded in Dockerfile

### Tasks Won't Start

- Check CloudWatch logs for error messages
- Verify security groups allow traffic between ALB and tasks
- Ensure ECR repository URI is correct in task definition
- Check that Docker image was pushed successfully

### Service Discovery Issues

- Frontend cannot reach backend: Verify backend task is running
- Use `backend` hostname from frontend (Service Connect DNS)
- Check security group allows 3000 port between services

## Next Steps

1. **Add HTTPS/SSL**: Configure ACM certificate and ALB listener
2. **Database**: Add RDS (PostgreSQL/MySQL) if needed
3. **Secrets Management**: Use AWS Secrets Manager for sensitive data
4. **Auto Scaling**: Add Application Auto Scaling based on CPU/memory
5. **Monitoring**: Set up CloudWatch alarms and SNS notifications
6. **Custom Domain**: Route 53 for custom domain names

## Support

For issues or questions:
1. Check CloudFormation Events for error details
2. Review CloudWatch Logs
3. Check IAM permissions for service roles
4. Verify VPC and security group configurations
