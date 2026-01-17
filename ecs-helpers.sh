#!/bin/bash

# ECS Deployment Helper Commands
# Collection of useful AWS CLI commands for managing your ECS deployment

# ==================== STACK MANAGEMENT ====================

# View stack status
view-stack-status() {
    local stack_name="${1:-ecs-app-stack}"
    local region="${2:-us-east-1}"
    echo "Stack Status:"
    aws cloudformation describe-stacks \
        --stack-name "$stack_name" \
        --region "$region" \
        --query 'Stacks[0].[StackName,StackStatus,CreationTime,LastUpdatedTime]' \
        --output table
}

# List all stacks
list-all-stacks() {
    local region="${1:-us-east-1}"
    aws cloudformation list-stacks \
        --stack-status-filter CREATE_COMPLETE UPDATE_COMPLETE \
        --region "$region" \
        --query 'StackSummaries[*].[StackName,StackStatus,CreationTime]' \
        --output table
}

# Get stack outputs
get-stack-outputs() {
    local stack_name="${1:-ecs-app-stack}"
    local region="${2:-us-east-1}"
    echo "Stack Outputs:"
    aws cloudformation describe-stacks \
        --stack-name "$stack_name" \
        --region "$region" \
        --query 'Stacks[0].Outputs' \
        --output table
}

# Delete stack
delete-stack() {
    local stack_name="${1:-ecs-app-stack}"
    local region="${2:-us-east-1}"
    echo "⚠️  Deleting stack: $stack_name"
    read -p "Are you sure? (yes/no) " confirm
    if [ "$confirm" = "yes" ]; then
        aws cloudformation delete-stack \
            --stack-name "$stack_name" \
            --region "$region"
        echo "Stack deletion initiated. Check status with: view-stack-status $stack_name"
    else
        echo "Cancelled."
    fi
}

# ==================== ECS CLUSTER MANAGEMENT ====================

# List clusters
list-clusters() {
    local region="${1:-us-east-1}"
    echo "ECS Clusters:"
    aws ecs list-clusters --region "$region" --query 'clusterArns' --output text | tr '\t' '\n'
}

# List services in cluster
list-services() {
    local cluster="${1:-production-cluster}"
    local region="${2:-us-east-1}"
    echo "Services in cluster: $cluster"
    aws ecs list-services \
        --cluster "$cluster" \
        --region "$region" \
        --query 'serviceArns' \
        --output text | tr '\t' '\n'
}

# Get service details
get-service-details() {
    local cluster="${1:-production-cluster}"
    local service="${2:-production-frontend-service}"
    local region="${3:-us-east-1}"
    echo "Service Details:"
    aws ecs describe-services \
        --cluster "$cluster" \
        --services "$service" \
        --region "$region" \
        --query 'services[0].[serviceName,status,runningCount,desiredCount,deployments[0].status]' \
        --output table
}

# List tasks in service
list-tasks() {
    local cluster="${1:-production-cluster}"
    local region="${2:-us-east-1}"
    echo "Tasks in cluster:"
    aws ecs list-tasks \
        --cluster "$cluster" \
        --region "$region" \
        --query 'taskArns' \
        --output text | tr '\t' '\n'
}

# Get task details
get-task-details() {
    local cluster="${1:-production-cluster}"
    local task_arn="${2}"
    local region="${3:-us-east-1}"
    
    if [ -z "$task_arn" ]; then
        echo "Usage: get-task-details <cluster> <task-arn> [region]"
        return 1
    fi
    
    aws ecs describe-tasks \
        --cluster "$cluster" \
        --tasks "$task_arn" \
        --region "$region" \
        --query 'tasks[0].[taskArn,lastStatus,taskDefinitionArn]' \
        --output table
}

# ==================== SERVICE MANAGEMENT ====================

# Scale service
scale-service() {
    local cluster="${1:-production-cluster}"
    local service="${2:-production-backend-service}"
    local count="${3:-2}"
    local region="${4:-us-east-1}"
    
    if [ -z "$count" ]; then
        echo "Usage: scale-service <cluster> <service> <count> [region]"
        return 1
    fi
    
    echo "Scaling $service to $count tasks..."
    aws ecs update-service \
        --cluster "$cluster" \
        --service "$service" \
        --desired-count "$count" \
        --region "$region"
    echo "✓ Service updated. Check status with: get-service-details $cluster $service"
}

# Restart service (forces new deployment)
restart-service() {
    local cluster="${1:-production-cluster}"
    local service="${2:-production-backend-service}"
    local region="${3:-us-east-1}"
    
    echo "Restarting service: $service"
    aws ecs update-service \
        --cluster "$cluster" \
        --service "$service" \
        --force-new-deployment \
        --region "$region"
    echo "✓ Service restart initiated."
}

# ==================== ECR MANAGEMENT ====================

# List ECR repositories
list-ecr-repos() {
    local region="${1:-us-east-1}"
    echo "ECR Repositories:"
    aws ecr describe-repositories \
        --region "$region" \
        --query 'repositories[*].[repositoryName,repositoryUri,createdAt]' \
        --output table
}

# List images in repository
list-ecr-images() {
    local repo="${1:-production-backend}"
    local region="${2:-us-east-1}"
    echo "Images in: $repo"
    aws ecr list-images \
        --repository-name "$repo" \
        --region "$region" \
        --query 'imageIds' \
        --output table
}

# Get repository URI
get-ecr-uri() {
    local repo="${1:-production-backend}"
    local region="${2:-us-east-1}"
    aws ecr describe-repositories \
        --repository-names "$repo" \
        --region "$region" \
        --query 'repositories[0].repositoryUri' \
        --output text
}

# ==================== LOGS & MONITORING ====================

# View logs
view-logs() {
    local log_group="${1:-/ecs/production}"
    local region="${2:-us-east-1}"
    echo "Viewing logs from: $log_group"
    aws logs tail "$log_group" \
        --follow \
        --region "$region" \
        --format short
}

# View logs with filter
view-logs-filter() {
    local log_group="${1:-/ecs/production}"
    local filter="${2:-ERROR}"
    local region="${3:-us-east-1}"
    echo "Viewing logs matching: $filter"
    aws logs tail "$log_group" \
        --follow \
        --filter-pattern "$filter" \
        --region "$region" \
        --format short
}

# Get logs for specific task
get-task-logs() {
    local log_group="${1:-/ecs/production}"
    local task_id="${2}"
    local region="${3:-us-east-1}"
    
    if [ -z "$task_id" ]; then
        echo "Usage: get-task-logs <log-group> <task-id> [region]"
        return 1
    fi
    
    echo "Logs for task: $task_id"
    aws logs filter-log-events \
        --log-group-name "$log_group" \
        --filter-pattern "$task_id" \
        --region "$region" \
        --query 'events[*].[timestamp,message]' \
        --output text
}

# Get ALB endpoint
get-alb-endpoint() {
    local stack_name="${1:-ecs-app-stack}"
    local region="${2:-us-east-1}"
    echo "Application URL:"
    aws cloudformation describe-stacks \
        --stack-name "$stack_name" \
        --region "$region" \
        --query 'Stacks[0].Outputs[?OutputKey==`ALBEndpoint`].OutputValue' \
        --output text
}

# ==================== PIPELINE MANAGEMENT ====================

# List pipelines
list-pipelines() {
    local region="${1:-us-east-1}"
    echo "CodePipelines:"
    aws codepipeline list-pipelines \
        --region "$region" \
        --query 'pipelines[*].[name,created,updated]' \
        --output table
}

# Get pipeline status
get-pipeline-status() {
    local pipeline="${1:-production-pipeline}"
    local region="${2:-us-east-1}"
    echo "Pipeline Status:"
    aws codepipeline get-pipeline-state \
        --name "$pipeline" \
        --region "$region" \
        --query 'stageStates[*].[stageName,latestExecution.status]' \
        --output table
}

# Manually trigger pipeline
trigger-pipeline() {
    local pipeline="${1:-production-pipeline}"
    local region="${2:-us-east-1}"
    echo "Triggering pipeline: $pipeline"
    aws codepipeline start-pipeline-execution \
        --name "$pipeline" \
        --region "$region"
    echo "✓ Pipeline execution started."
}

# Get pipeline execution details
get-pipeline-execution() {
    local pipeline="${1:-production-pipeline}"
    local region="${2:-us-east-1}"
    echo "Latest Pipeline Execution:"
    aws codepipeline get-pipeline-state \
        --name "$pipeline" \
        --region "$region" \
        --query 'created,metadata' \
        --output text
}

# ==================== TROUBLESHOOTING ====================

# Check task health
check-task-health() {
    local cluster="${1:-production-cluster}"
    local service="${2:-production-backend-service}"
    local region="${3:-us-east-1}"
    
    echo "Checking health for: $service"
    echo ""
    
    # Get service details
    echo "=== Service Status ==="
    aws ecs describe-services \
        --cluster "$cluster" \
        --services "$service" \
        --region "$region" \
        --query 'services[0].[serviceName,status,runningCount,desiredCount]' \
        --output table
    
    # Get recent deployments
    echo ""
    echo "=== Recent Deployments ==="
    aws ecs describe-services \
        --cluster "$cluster" \
        --services "$service" \
        --region "$region" \
        --query 'services[0].deployments[*].[id,status,runningCount,desiredCount,createdAt]' \
        --output table
    
    # Get task details
    echo ""
    echo "=== Running Tasks ==="
    local task_arns=$(aws ecs list-tasks \
        --cluster "$cluster" \
        --service-name "$service" \
        --region "$region" \
        --query 'taskArns' \
        --output text)
    
    if [ -n "$task_arns" ]; then
        aws ecs describe-tasks \
            --cluster "$cluster" \
            --tasks $task_arns \
            --region "$region" \
            --query 'tasks[*].[taskArn,lastStatus,launchType,createdAt]' \
            --output table
    else
        echo "No running tasks found."
    fi
}

# Show common errors and solutions
troubleshoot() {
    cat << EOF
=== COMMON ECS DEPLOYMENT ISSUES ===

1. **Tasks won't start (PROVISIONING stuck)**
   - Check security group allows required ports
   - Verify ECR repository exists
   - Check IAM task execution role permissions
   - View logs: view-logs /ecs/production

2. **Service failing health checks**
   - Verify application is listening on correct port
   - Check health check path is correct
   - Increase HealthyThresholdCount if app is slow to start
   - View logs: view-logs /ecs/production ERROR

3. **Pipeline build fails**
   - Check GitHub token is valid
   - View build logs in CodeBuild console
   - Verify Dockerfile syntax
   - Check repository path in buildspec.yml

4. **Backend can't connect to frontend**
   - Verify Service Connect namespace DNS
   - Check security group allows inter-service communication
   - Ensure hostname matches service name

5. **ALB can't reach tasks**
   - Verify security group ingress rules
   - Check target group health checks
   - Ensure subnet routing is correct
   - View target health: aws elbv2 describe-target-health

QUICK COMMANDS:
- Check stack: view-stack-status
- View service status: get-service-details production-cluster production-backend-service
- View logs: view-logs /ecs/production
- Check health: check-task-health
EOF
}

# ==================== EXPORT FUNCTIONS ====================

# Display available commands
help() {
    cat << EOF
=== ECS Deployment Helper Commands ===

STACK MANAGEMENT:
  view-stack-status [stack-name] [region]
  list-all-stacks [region]
  get-stack-outputs [stack-name] [region]
  delete-stack [stack-name] [region]

ECS CLUSTER:
  list-clusters [region]
  list-services [cluster] [region]
  get-service-details [cluster] [service] [region]
  list-tasks [cluster] [region]
  get-task-details [cluster] [task-arn] [region]

SERVICE MANAGEMENT:
  scale-service [cluster] [service] [count] [region]
  restart-service [cluster] [service] [region]

ECR REPOSITORIES:
  list-ecr-repos [region]
  list-ecr-images [repo] [region]
  get-ecr-uri [repo] [region]

LOGS & MONITORING:
  view-logs [log-group] [region]
  view-logs-filter [log-group] [filter] [region]
  get-task-logs [log-group] [task-id] [region]
  get-alb-endpoint [stack-name] [region]

PIPELINE:
  list-pipelines [region]
  get-pipeline-status [pipeline] [region]
  trigger-pipeline [pipeline] [region]

TROUBLESHOOTING:
  check-task-health [cluster] [service] [region]
  troubleshoot

UTILITY:
  help

EXAMPLES:
  view-stack-status ecs-app-stack us-east-1
  list-clusters us-east-1
  scale-service production-cluster production-backend-service 3
  view-logs /ecs/production
  check-task-health production-cluster production-backend-service
EOF
}

# Display help if no command provided
if [ $# -eq 0 ]; then
    help
fi
