# Advanced ECS CloudFormation Configuration

This file documents additional features and advanced configurations you can add to your CloudFormation template.

## Features Included in Base Template

✅ VPC with public/private subnets across 2 AZs
✅ Security groups with proper ingress/egress rules
✅ ECS Fargate cluster with task definitions
✅ Application Load Balancer with health checks
✅ Service Connect for service-to-service communication
✅ ECR repositories for backend and frontend
✅ CodePipeline with GitHub integration
✅ CodeBuild for building Docker images
✅ CloudWatch Logs integration
✅ IAM roles with least privilege access

## Advanced Features (Optional Add-ons)

### 1. Application Auto Scaling

Add automatic scaling based on CPU/memory metrics:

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

BackendAutoScalingPolicy:
  Type: AWS::ApplicationAutoScaling::ScalingPolicy
  Properties:
    PolicyName: backend-scaling-policy
    PolicyType: TargetTrackingScaling
    ScalingTargetId: !Ref BackendAutoScalingTarget
    TargetTrackingScalingPolicyConfiguration:
      TargetValue: 70.0
      PredefinedMetricSpecification:
        PredefinedMetricType: ECSServiceAverageCPUUtilization
      ScaleOutCooldown: 60
      ScaleInCooldown: 300
```

### 2. RDS Database

Add a PostgreSQL database:

```yaml
DBSecurityGroup:
  Type: AWS::EC2::SecurityGroup
  Properties:
    GroupDescription: Security group for RDS
    VpcId: !Ref VPC
    SecurityGroupIngress:
      - IpProtocol: tcp
        FromPort: 5432
        ToPort: 5432
        SourceSecurityGroupId: !Ref ECSSecurityGroup
    Tags:
      - Key: Name
        Value: !Sub '${EnvironmentName}-db-sg'

RDSInstance:
  Type: AWS::RDS::DBInstance
  Properties:
    DBInstanceIdentifier: !Sub '${EnvironmentName}-db'
    Engine: postgres
    EngineVersion: '15.3'
    DBInstanceClass: db.t3.micro
    AllocatedStorage: 20
    StorageType: gp3
    DBName: appdb
    MasterUsername: postgres
    MasterUserPassword: !Sub '{{resolve:secretsmanager:${DBSecret}:SecretString:password}}'
    VpcSecurityGroups:
      - !Ref DBSecurityGroup
    DBSubnetGroupName: !Ref DBSubnetGroup
    MultiAZ: true
    BackupRetentionPeriod: 7
    StorageEncrypted: true
    EnableCloudwatchLogsExports:
      - postgresql
    Tags:
      - Key: Name
        Value: !Sub '${EnvironmentName}-postgres'

DBSubnetGroup:
  Type: AWS::RDS::DBSubnetGroup
  Properties:
    DBSubnetGroupDescription: Subnet group for RDS
    SubnetIds:
      - !Ref PrivateSubnet1
      - !Ref PrivateSubnet2
    Tags:
      - Key: Name
        Value: !Sub '${EnvironmentName}-db-subnet-group'
```

### 3. AWS Secrets Manager

Manage sensitive credentials:

```yaml
DBSecret:
  Type: AWS::SecretsManager::Secret
  Properties:
    Name: !Sub '${EnvironmentName}/db/password'
    GenerateSecretString:
      SecretStringTemplate: '{"username": "postgres"}'
      GenerateStringKey: password
      PasswordLength: 32
      ExcludeCharacters: '"@/\'

AppSecret:
  Type: AWS::SecretsManager::Secret
  Properties:
    Name: !Sub '${EnvironmentName}/app/secrets'
    SecretString: !Sub |
      {
        "database_url": "postgres://postgres:${DBSecret}@${RDSInstance.Endpoint.Address}:5432/appdb",
        "api_key": "your-api-key-here"
      }
```

### 4. HTTPS/SSL Certificate

Use AWS Certificate Manager with ALB:

```yaml
Certificate:
  Type: AWS::CertificateManager::Certificate
  Properties:
    DomainName: !Ref DomainName
    SubjectAlternativeNames:
      - !Sub '*.${DomainName}'
    ValidationMethod: DNS
    Tags:
      - Key: Name
        Value: !Sub '${EnvironmentName}-certificate'

HTTPSListener:
  Type: AWS::ElasticLoadBalancingV2::Listener
  Properties:
    LoadBalancerArn: !Ref ALB
    Port: 443
    Protocol: HTTPS
    Certificates:
      - CertificateArn: !Ref Certificate
    DefaultActions:
      - Type: forward
        TargetGroupArn: !Ref ALBTargetGroupFrontend

# Redirect HTTP to HTTPS
HTTPListener:
  Type: AWS::ElasticLoadBalancingV2::Listener
  Properties:
    LoadBalancerArn: !Ref ALB
    Port: 80
    Protocol: HTTP
    DefaultActions:
      - Type: redirect
        RedirectConfig:
          Protocol: HTTPS
          Port: '443'
          StatusCode: HTTP_301
```

### 5. CloudWatch Alarms

Monitor your application:

```yaml
BackendCPUAlarm:
  Type: AWS::CloudWatch::Alarm
  Properties:
    AlarmName: !Sub '${EnvironmentName}-backend-cpu-high'
    AlarmDescription: Alert when backend CPU is high
    MetricName: CPUUtilization
    Namespace: AWS/ECS
    Statistic: Average
    Period: 300
    EvaluationPeriods: 2
    Threshold: 80
    ComparisonOperator: GreaterThanThreshold
    Dimensions:
      - Name: ServiceName
        Value: !Ref BackendService
      - Name: ClusterName
        Value: !Ref ECSCluster
    AlarmActions:
      - !Ref SNSTopic

BackendMemoryAlarm:
  Type: AWS::CloudWatch::Alarm
  Properties:
    AlarmName: !Sub '${EnvironmentName}-backend-memory-high'
    AlarmDescription: Alert when backend memory is high
    MetricName: MemoryUtilization
    Namespace: AWS/ECS
    Statistic: Average
    Period: 300
    EvaluationPeriods: 2
    Threshold: 80
    ComparisonOperator: GreaterThanThreshold
    Dimensions:
      - Name: ServiceName
        Value: !Ref BackendService
      - Name: ClusterName
        Value: !Ref ECSCluster
    AlarmActions:
      - !Ref SNSTopic

ALBUnhealthyHostsAlarm:
  Type: AWS::CloudWatch::Alarm
  Properties:
    AlarmName: !Sub '${EnvironmentName}-alb-unhealthy-hosts'
    AlarmDescription: Alert when ALB has unhealthy targets
    MetricName: UnHealthyHostCount
    Namespace: AWS/ApplicationELB
    Statistic: Average
    Period: 60
    EvaluationPeriods: 2
    Threshold: 0
    ComparisonOperator: GreaterThanThreshold
    Dimensions:
      - Name: LoadBalancer
        Value: !GetAtt ALB.LoadBalancerFullName
      - Name: TargetGroup
        Value: !GetAtt ALBTargetGroupFrontend.TargetGroupFullName
    AlarmActions:
      - !Ref SNSTopic

SNSTopic:
  Type: AWS::SNS::Topic
  Properties:
    TopicName: !Sub '${EnvironmentName}-alerts'
    DisplayName: !Sub '${EnvironmentName} Alerts'

SNSTopicSubscription:
  Type: AWS::SNS::Subscription
  Properties:
    TopicArn: !Ref SNSTopic
    Protocol: email
    Endpoint: your-email@example.com  # Change this
```

### 6. S3 for Static Assets

Store and serve static files:

```yaml
StaticAssetsBucket:
  Type: AWS::S3::Bucket
  Properties:
    BucketName: !Sub '${EnvironmentName}-assets-${AWS::AccountId}'
    VersioningConfiguration:
      Status: Enabled
    PublicAccessBlockConfiguration:
      BlockPublicAcls: true
      BlockPublicPolicy: true
      IgnorePublicAcls: true
      RestrictPublicBuckets: true
    Tags:
      - Key: Name
        Value: !Sub '${EnvironmentName}-assets'

CloudFront:
  Type: AWS::CloudFront::Distribution
  Properties:
    DistributionConfig:
      Enabled: true
      DefaultCacheBehavior:
        ViewerProtocolPolicy: https-only
        TargetOriginId: S3Origin
        ForwardedValues:
          QueryString: false
      Origins:
        - Id: S3Origin
          DomainName: !GetAtt StaticAssetsBucket.RegionalDomainName
          S3OriginConfig:
            OriginAccessIdentity: !Sub 'origin-access-identity/cloudfront/${CloudFrontOAI}'
      Comment: !Sub 'CDN for ${EnvironmentName}'

CloudFrontOAI:
  Type: AWS::CloudFront::CloudFrontOriginAccessIdentity
  Properties:
    CloudFrontOriginAccessIdentityConfig:
      Comment: !Sub 'OAI for ${EnvironmentName}'
```

### 7. Enhanced CI/CD with Unit Tests

Add test stage to pipeline:

```yaml
TestBuildProject:
  Type: AWS::CodeBuild::Project
  Properties:
    Name: !Sub '${EnvironmentName}-test'
    ServiceRole: !GetAtt CodeBuildRole.Arn
    Artifacts:
      Type: CODEPIPELINE
    Environment:
      ComputeType: BUILD_GENERAL1_SMALL
      Image: aws/codebuild/standard:7.0
      Type: LINUX_CONTAINER
    Source:
      Type: CODEPIPELINE
      BuildSpec: |
        version: 0.2
        phases:
          install:
            commands:
              - echo "Running tests..."
              - cd backend
              - bundle install
          build:
            commands:
              - bundle exec rspec
              - cd ../frontend
              - npm install
              - npm run test
        artifacts:
          files:
            - '**/*'

# Add to Pipeline stages:
# - Name: Test
#   Actions:
#     - Name: UnitTests
#       ActionTypeId:
#         Category: Build
#         Owner: AWS
#         Provider: CodeBuild
#         Version: '1'
#       Configuration:
#         ProjectName: !Ref TestBuildProject
#       InputArtifacts:
#         - Name: SourceOutput
```

### 8. VPC Endpoints for Private Registry Access

Reduce data transfer costs:

```yaml
ECRApiEndpoint:
  Type: AWS::EC2::VPCEndpoint
  Properties:
    VpcId: !Ref VPC
    ServiceName: !Sub 'com.amazonaws.${AWS::Region}.ecr.api'
    VpcEndpointType: Interface
    PrivateDnsEnabled: true
    SubnetIds:
      - !Ref PrivateSubnet1
      - !Ref PrivateSubnet2
    SecurityGroupIds:
      - !Ref ECSSecurityGroup

ECRDkrEndpoint:
  Type: AWS::EC2::VPCEndpoint
  Properties:
    VpcId: !Ref VPC
    ServiceName: !Sub 'com.amazonaws.${AWS::Region}.ecr.dkr'
    VpcEndpointType: Interface
    PrivateDnsEnabled: true
    SubnetIds:
      - !Ref PrivateSubnet1
      - !Ref PrivateSubnet2
    SecurityGroupIds:
      - !Ref ECSSecurityGroup

S3Endpoint:
  Type: AWS::EC2::VPCEndpoint
  Properties:
    VpcId: !Ref VPC
    ServiceName: !Sub 'com.amazonaws.${AWS::Region}.s3'
    VpcEndpointType: Gateway
    RouteTableIds:
      - !Ref PrivateRouteTable
```

## Deployment Variations

### Development Environment
```bash
./deploy.sh -o username -t token -e development \
  --backend-count 1 --frontend-count 1
```

### Staging Environment
```bash
./deploy.sh -o username -t token -e staging \
  --backend-count 2 --frontend-count 2
```

### Production Environment
```bash
./deploy.sh -o username -t token -e production \
  --backend-count 3 --frontend-count 3 \
  --region us-west-2
```

## Cost Optimization Tips

1. **Use FARGATE_SPOT** for non-critical workloads (70% savings)
2. **Enable Container Insights** only in production
3. **Use t3/t4g instances** instead of general purpose
4. **Consolidate logs** to reduce CloudWatch costs
5. **Use NAT Instance** instead of NAT Gateway for dev (90% savings)
6. **Enable S3 lifecycle policies** for artifact retention
7. **Use Reserved Instances** for stable workloads

## Security Best Practices

1. ✅ Encrypt data in transit (TLS/HTTPS)
2. ✅ Encrypt data at rest (RDS encryption, S3 encryption)
3. ✅ Use Secrets Manager for credentials
4. ✅ Implement least privilege IAM policies
5. ✅ Enable VPC Flow Logs
6. ✅ Use security groups effectively
7. ✅ Enable CloudTrail for audit logging
8. ✅ Regularly scan container images
9. ✅ Use ECR image scanning
10. ✅ Implement network segmentation

## Monitoring & Observability

1. **CloudWatch Logs** - Application logs
2. **Container Insights** - ECS metrics
3. **X-Ray** - Distributed tracing
4. **CloudWatch Alarms** - Threshold alerts
5. **SNS** - Notifications

## Disaster Recovery

1. **Multi-AZ deployment** - Already included
2. **RDS automated backups** - 7 days default
3. **ECR image replication** - Across regions
4. **S3 versioning** - For artifacts
5. **Cross-region failover** - Advanced setup

## Next Steps

1. Choose which advanced features you need
2. Update the CloudFormation template
3. Test in a development environment first
4. Deploy to production with confidence
5. Monitor and optimize based on metrics
