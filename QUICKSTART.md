# ECS CloudFormation CI/CD Deployment - Quick Start

## What You Get

✅ **Complete Infrastructure as Code** - VPC, subnets, security groups, NAT Gateway
✅ **ECS Fargate** - Serverless container orchestration across 2 availability zones
✅ **Application Load Balancer** - Automatic load distribution and health checks
✅ **Fully Automated CI/CD** - GitHub → CodeBuild → ECR → ECS
✅ **Service Discovery** - Automatic service-to-service communication
✅ **CloudWatch Logs** - Centralized logging for debugging
✅ **Production Ready** - Multi-AZ, auto-recovery, monitoring

## Files Included

- **`cloudformation-ecs-cicd.yaml`** - Main CloudFormation template (800+ lines)
- **`deploy.sh`** - Automated deployment script
- **`ecs-helpers.sh`** - CLI helper functions for management
- **`DEPLOYMENT_GUIDE.md`** - Detailed deployment instructions
- **`ADVANCED_FEATURES.md`** - Optional add-ons (auto-scaling, RDS, HTTPS, etc.)

## 5-Minute Quick Start

### 1. Generate GitHub Token

```bash
# Go to GitHub Settings → Developer settings → Personal access tokens
# Create new token with 'repo' scope
# Copy token to clipboard (you'll need this in step 3)
```

### 2. Make Script Executable

```bash
chmod +x deploy.sh ecs-helpers.sh
```

### 3. Deploy Stack

```bash
./deploy.sh -o YOUR_GITHUB_USERNAME -t YOUR_GITHUB_TOKEN
```

That's it! The script will:
- Create VPC, subnets, and security groups
- Set up ECS cluster and services
- Create ECR repositories
- Configure CodePipeline with GitHub integration
- Output your application URL

### 4. Make a Commit to Trigger Deployment

```bash
git add .
git commit -m "Trigger deployment"
git push origin main
```

### 5. Access Your Application

```bash
# Get the ALB endpoint
./ecs-helpers.sh get-alb-endpoint

# Or manually check CloudFormation outputs
aws cloudformation describe-stacks \
  --stack-name ecs-app-stack \
  --query 'Stacks[0].Outputs'
```

## What Happens Next

1. **Pipeline Triggers** - Automatically on every push to main branch
2. **Build Phase** - Backend and frontend build in parallel (2-3 min)
3. **Push to ECR** - Docker images tagged with commit hash
4. **Deploy to ECS** - Services updated with new images
5. **Health Checks** - ALB verifies tasks are running
6. **Application Live** - Available at ALB endpoint

## Common Operations

```bash
# View application logs
source ecs-helpers.sh
view-logs /ecs/production

# Scale backend to 4 tasks
scale-service production-cluster production-backend-service 4

# Restart frontend service
restart-service production-cluster production-frontend-service

# Check service health
check-task-health production-cluster production-backend-service

# View all available commands
help
```

## Estimated Costs (per month)

- **ALB**: ~$16 + data transfer
- **Fargate (2 tasks × 2 services)**: ~$30-60
- **NAT Gateway**: ~$32
- **ECR**: ~$0.5 per GB (usually <$1)
- **CloudWatch**: <$5
- **Total**: ~$85-115/month

## Cost Optimization

To reduce costs:

1. **Use FARGATE_SPOT** for non-critical services (70% savings)
2. **Reduce desired counts** from 2 to 1 in development
3. **Use NAT Instance** instead of NAT Gateway (~$5 vs $32/month)
4. **Remove unused features** (remove RDS, CloudFront if not needed)
5. **Use Reserved Instances** for stable production workloads

## Troubleshooting

### Pipeline won't start
- Check GitHub token is valid: `git clone https://YOUR_TOKEN@github.com/owner/repo.git`
- Verify repository name matches

### Tasks failing to start
- View logs: `source ecs-helpers.sh && view-logs /ecs/production`
- Check security groups: ALB → ECS tasks on port 80/3000

### ALB returning 502 errors
- Check target health: `aws elbv2 describe-target-health`
- Ensure health check path is correct
- Verify application is listening on correct port

### Build stuck
- Check CodeBuild logs in AWS Console
- Verify Dockerfile is in correct directory
- Check for syntax errors in docker-compose.yml

## Next Steps

1. **Setup Monitoring**: Add CloudWatch alarms (see ADVANCED_FEATURES.md)
2. **Add HTTPS**: Configure ACM certificate and ALB listener
3. **Add Database**: Deploy RDS PostgreSQL (see ADVANCED_FEATURES.md)
4. **Enable Auto-Scaling**: Scale services automatically (see ADVANCED_FEATURES.md)
5. **Custom Domain**: Route 53 for your domain name

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                    GitHub Repository                         │
│                    (source code)                             │
└────────────────────┬────────────────────────────────────────┘
                     │ (on push)
                     ↓
        ┌────────────────────────────┐
        │      CodePipeline          │
        │    (Orchestration)         │
        └────────────┬───────────────┘
                     │
         ┌───────────┴──────────────┐
         ↓                          ↓
    ┌──────────┐            ┌──────────┐
    │CodeBuild │            │CodeBuild │
    │(Backend) │            │(Frontend)│
    └────┬─────┘            └────┬─────┘
         │                       │
         └───────────┬───────────┘
                     ↓
        ┌────────────────────────────┐
        │    ECR Repositories        │
        │ (backend & frontend images)│
        └────────────┬───────────────┘
                     │
                     ↓
    ┌────────────────────────────────────────┐
    │        ECS Fargate Cluster             │
    │                                        │
    │  ┌──────────────────────────────────┐ │
    │  │   Application Load Balancer      │ │
    │  │   (:80 → frontend)               │ │
    │  └──────────────┬───────────────────┘ │
    │                 │                      │
    │  ┌──────────────┴────────────────┐    │
    │  │                               │    │
    │  ↓                               ↓    │
    │ ┌──────────────┐        ┌──────────┐ │
    │ │  Frontend    │ ←→     │ Backend  │ │
    │ │  (Nginx)     │        │ (Rails)  │ │
    │ │  (:80)       │        │ (:3000)  │ │
    │ └──────────────┘        └──────────┘ │
    │                                      │
    │  Service Connect DNS:                │
    │  frontend → backend:3000             │
    │                                      │
    └────────────────────────────────────────┘

VPC: 10.0.0.0/16
Public Subnets: 10.0.1.0/24, 10.0.2.0/24
Private Subnets: 10.0.11.0/24, 10.0.12.0/24
```

## Key Features Explained

### 🔄 Continuous Deployment
- Every push to main branch triggers automated deployment
- Build and deploy in parallel for faster iterations
- Automatic rollback on errors

### 🔐 Security
- Private subnets for ECS tasks
- NAT Gateway for outbound traffic
- Security groups restrict traffic by port
- IAM roles follow least privilege principle

### 📊 Monitoring & Logging
- CloudWatch Logs for application output
- Container Insights for ECS metrics
- Health checks for ALB targets

### 🌍 High Availability
- Multi-AZ deployment across 2 availability zones
- Automatic task recovery on failure
- Load balancing across tasks

### 🚀 Scalability
- Easy horizontal scaling (add more tasks)
- Optional auto-scaling based on CPU/memory
- Fargate handles infrastructure management

## Support & Documentation

- **General Info**: See README.md in project root
- **Deployment Details**: Read DEPLOYMENT_GUIDE.md
- **Advanced Setup**: Check ADVANCED_FEATURES.md
- **CLI Commands**: Run `source ecs-helpers.sh && help`

## Clean Up

To delete all resources and avoid charges:

```bash
aws cloudformation delete-stack --stack-name ecs-app-stack
```

⚠️ **Warning**: This will delete everything including ECR repositories with images.

---

**Ready?** Run `./deploy.sh -o YOUR_USERNAME -t YOUR_TOKEN` to get started!
