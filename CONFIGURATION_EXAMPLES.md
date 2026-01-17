# CloudFormation Stack - Configuration Examples

## Overview

This document provides example configurations for different deployment scenarios.

## Example 1: Development Environment

**Use Case**: Local testing and development
**Characteristics**: Single task, minimal resources, low cost

```bash
./deploy.sh \
  -o your-username \
  -t your-github-token \
  -e development \
  --backend-count 1 \
  --frontend-count 1 \
  --region us-east-1 \
  -s dev-app-stack
```

**Expected costs**: ~$40-50/month

**Characteristics**:
- Single task per service (no redundancy)
- t3.micro equivalent resources
- Basic monitoring only
- Direct application access for testing

## Example 2: Staging Environment

**Use Case**: Pre-production testing and QA
**Characteristics**: 2 tasks, moderate resources, medium cost

```bash
./deploy.sh \
  -o your-username \
  -t your-github-token \
  -e staging \
  --backend-count 2 \
  --frontend-count 2 \
  --region us-east-1 \
  -s staging-app-stack
```

**Expected costs**: ~$85-115/month

**Characteristics**:
- Multi-AZ deployment
- Dual tasks for redundancy
- Health checks enabled
- Full monitoring and logging

## Example 3: Production Environment

**Use Case**: Customer-facing application
**Characteristics**: 3+ tasks, auto-scaling, comprehensive monitoring

```bash
./deploy.sh \
  -o your-username \
  -t your-github-token \
  -e production \
  --backend-count 3 \
  --frontend-count 3 \
  --region us-east-1 \
  -s prod-app-stack
```

**Then add auto-scaling** (from ADVANCED_FEATURES.md):

```yaml
# Add to template:
BackendAutoScalingTarget:
  Type: AWS::ApplicationAutoScaling::ScalableTarget
  Properties:
    MaxCapacity: 10
    MinCapacity: 3
    ...
```

**Expected costs**: ~$150-250/month (with auto-scaling)

**Characteristics**:
- Multi-AZ with auto-scaling
- Container Insights enabled
- CloudWatch alarms configured
- Production-grade monitoring

## Example 4: Multi-Region Deployment

**Primary Region** (us-east-1):
```bash
./deploy.sh -o user -t token -e prod-us-east -s prod-app-stack-us-east-1 --region us-east-1
```

**Backup Region** (us-west-2):
```bash
./deploy.sh -o user -t token -e prod-us-west -s prod-app-stack-us-west-2 --region us-west-2
```

Use Route 53 failover policy to automatically switch regions on failure.

## Parameter Reference

### Stack Creation Parameters

```yaml
GitHubToken:
  Description: GitHub personal access token
  Type: String
  Example: ghp_16C7e42F292c6912E7710c838347Ae178B4a

GitHubOwner:
  Description: GitHub repository owner/username
  Type: String
  Example: john-doe

GitHubRepo:
  Description: GitHub repository name
  Type: String
  Default: ecs-service
  Example: my-awesome-app

GitHubBranch:
  Description: Branch to deploy from
  Type: String
  Default: main
  Allowed: [main, develop, staging]

EnvironmentName:
  Description: Environment identifier
  Type: String
  Allowed: [development, staging, production]
  Examples:
    - development (dev-only resources)
    - staging (pre-production)
    - production (customer-facing)

BackendDesiredCount:
  Description: Number of backend tasks
  Type: Number
  Range: 1-10
  Recommended:
    development: 1
    staging: 2
    production: 3+

FrontendDesiredCount:
  Description: Number of frontend tasks
  Type: Number
  Range: 1-10
  Recommended:
    development: 1
    staging: 2
    production: 2-4
```

## CloudFormation Outputs

After deployment, these outputs are available:

```
ALBEndpoint:
  Value: ecs-app-stack-alb-1234567890.us-east-1.elb.amazonaws.com
  Description: Application URL

ECRBackendRepository:
  Value: 123456789012.dkr.ecr.us-east-1.amazonaws.com/production-backend
  Description: ECR repository for backend images

ECRFrontendRepository:
  Value: 123456789012.dkr.ecr.us-east-1.amazonaws.com/production-frontend
  Description: ECR repository for frontend images

ECSClusterName:
  Value: production-cluster
  Description: ECS cluster identifier

PipelineUrl:
  Value: https://console.aws.amazon.com/codepipeline/...
  Description: Direct link to CodePipeline console

ServiceNamespaceArn:
  Value: arn:aws:servicediscovery:us-east-1:...
  Description: Service Connect namespace for service-to-service communication
```

## Cost Breakdown by Component

### Fixed Monthly Costs

| Component | Development | Staging | Production |
|-----------|------------|---------|-----------|
| **ALB** | $16 | $16 | $16 |
| **NAT Gateway** | $0 (no NAT) | $32 | $32 |
| **CloudWatch Logs** | $1 | $3 | $10 |
| **ECR Storage** | $1 | $2 | $5 |
| **Total Fixed** | **$18** | **$53** | **$63** |

### Variable Costs (Per Hour)

| Component | Development | Staging | Production |
|-----------|------------|---------|-----------|
| **Fargate (256/512)** | $0.04 | $0.08 | $0.12 |
| **Fargate (512/1024)** | $0.08 | $0.16 | $0.24 |
| **Fargate Spot (70% off)** | $0.01 | $0.03 | $0.04 |

### Estimated Monthly Totals

```
Development (1 backend, 1 frontend, 256/512):
  Fixed: $18
  Variable: ($0.04 × 2 tasks × 730 hours) = $58.40
  Total: ~$76/month

Staging (2 backend, 2 frontend, 256/512):
  Fixed: $53
  Variable: ($0.04 × 4 tasks × 730 hours) = $116.80
  Total: ~$170/month

Production (3 backend, 3 frontend, 512/1024, with auto-scaling 3-10 tasks avg):
  Fixed: $63
  Variable: ($0.08 × 6.5 avg tasks × 730 hours) = $380
  Total: ~$443/month

Production (With Spot instances for non-critical tasks):
  Fixed: $63
  Variable: ($0.08 × 3 standard + $0.03 × 3.5 spot × 730 hours) = $251
  Total: ~$314/month
```

## Environment-Specific Configurations

### Development - Minimal Cost

```bash
# Single instance per service
./deploy.sh \
  -o user -t token \
  -e dev \
  --backend-count 1 \
  --frontend-count 1 \
  --region us-east-1 \
  -s dev-stack

# Update template to use smaller task size
# CPU: 256, Memory: 512
```

**Additional modifications** (edit template):
- Remove NAT Gateway, use NAT Instance instead (~$5/month)
- Disable Container Insights
- Use daily log retention

### Staging - Balanced

```bash
./deploy.sh \
  -o user -t token \
  -e staging \
  --backend-count 2 \
  --frontend-count 2 \
  --region us-east-1 \
  -s staging-stack

# CPU: 256, Memory: 512 (medium)
# Enable health checks
# CloudWatch monitoring enabled
```

### Production - High Availability

```bash
./deploy.sh \
  -o user -t token \
  -e prod \
  --backend-count 3 \
  --frontend-count 3 \
  --region us-east-1 \
  -s prod-stack

# Add to template:
# - Auto-scaling (min: 3, max: 10)
# - RDS database with multi-AZ
# - ElastiCache for sessions
# - CloudFront CDN for static assets
# - WAF for security
# - HTTPS/SSL certificate
```

## Common Customizations

### Add Custom Domain

1. Register domain in Route 53
2. Create certificate in ACM
3. Add to CloudFormation:

```yaml
DomainName:
  Type: String
  Description: Your custom domain
  Default: example.com

Listener:
  Modifications:
    - Add 443 listener with certificate
    - Add redirect from 80→443
```

### Add RDS Database

Uncomment in `ADVANCED_FEATURES.md` and add:

```yaml
DBInstance:
  Properties:
    DBInstanceClass: db.t3.micro  # dev
    # or db.t3.small (staging)
    # or db.t3.medium (prod)
```

### Add ElastiCache

For session storage:

```yaml
CacheSubnetGroup:
  Type: AWS::ElastiCache::SubnetGroup

RedisCluster:
  Type: AWS::ElastiCache::CacheCluster
  Properties:
    CacheNodeType: cache.t3.micro
    Engine: redis
    NumCacheNodes: 1  # dev/staging
    # NumCacheNodes: 3 (prod with replication)
```

### Enable Auto-Scaling

```yaml
TargetTrackingScalingPolicy:
  Properties:
    TargetValue: 70  # CPU target
    ScaleOutCooldown: 60
    ScaleInCooldown: 300
```

## Switching Between Environments

```bash
# Deploy to development
./deploy.sh -o user -t token -e development -s dev-app-stack

# ... test and verify ...

# Deploy to staging
./deploy.sh -o user -t token -e staging -s staging-app-stack

# ... run acceptance tests ...

# Deploy to production
./deploy.sh -o user -t token -e production -s prod-app-stack
```

## Monitoring Commands

```bash
# View all stacks
aws cloudformation list-stacks --query 'StackSummaries[].[StackName,StackStatus]'

# Get costs estimate
aws ce get-cost-and-usage \
  --time-period Start=2024-01-01,End=2024-01-31 \
  --granularity MONTHLY \
  --metrics BlendedCost \
  --group-by Type=DIMENSION,Key=SERVICE

# Compare environments
aws ecs describe-services \
  --cluster production-cluster \
  --services production-backend-service production-frontend-service \
  --query 'services[*].[serviceName,runningCount,desiredCount]'
```

## Cleanup by Environment

```bash
# Delete development stack
aws cloudformation delete-stack --stack-name dev-app-stack

# Delete staging stack
aws cloudformation delete-stack --stack-name staging-app-stack

# Delete production stack (be careful!)
aws cloudformation delete-stack --stack-name prod-app-stack
```

## Best Practices

1. **Use consistent naming** - Include environment in stack name
2. **Start with development** - Test configuration before production
3. **Monitor costs** - Set up budget alerts
4. **Use auto-scaling** - For production workloads
5. **Enable logging** - For troubleshooting and audit
6. **Backup ECR images** - Implement lifecycle policies
7. **Use Secrets Manager** - For sensitive data
8. **Enable container scanning** - For security vulnerabilities
