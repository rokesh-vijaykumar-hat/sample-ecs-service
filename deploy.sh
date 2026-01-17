#!/bin/bash

# ECS Deployment Script
# This script deploys the CloudFormation stack for ECS with CI/CD pipeline

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Default values
STACK_NAME="ecs-app-stack"
ENVIRONMENT_NAME="production"
GITHUB_BRANCH="main"
BACKEND_DESIRED_COUNT=2
FRONTEND_DESIRED_COUNT=2

# Function to print colored output
print_info() {
    echo -e "${GREEN}ℹ ${NC}$1"
}

print_error() {
    echo -e "${RED}✗ ${NC}$1"
}

print_warning() {
    echo -e "${YELLOW}⚠ ${NC}$1"
}

# Function to print usage
usage() {
    cat << EOF
Usage: ./deploy.sh [OPTIONS]

OPTIONS:
    -o, --owner OWNER               GitHub repository owner (required)
    -r, --repo REPO                 GitHub repository name (default: ecs-service)
    -t, --token TOKEN               GitHub personal access token (required)
    -b, --branch BRANCH             GitHub branch (default: main)
    -s, --stack-name STACK_NAME     CloudFormation stack name (default: ecs-app-stack)
    -e, --environment ENV           Environment name (default: production)
    --backend-count COUNT           Desired backend task count (default: 2)
    --frontend-count COUNT          Desired frontend task count (default: 2)
    --region REGION                 AWS region (default: us-east-1)
    -h, --help                      Show this help message

EXAMPLES:
    ./deploy.sh -o myusername -t ghp_xxxxx
    ./deploy.sh -o myusername -r my-app -t ghp_xxxxx -e staging --backend-count 1
EOF
    exit 1
}

# Parse arguments
GITHUB_OWNER=""
GITHUB_REPO="ecs-service"
GITHUB_TOKEN=""
AWS_REGION="us-east-1"

while [[ $# -gt 0 ]]; do
    case $1 in
        -o|--owner) GITHUB_OWNER="$2"; shift 2 ;;
        -r|--repo) GITHUB_REPO="$2"; shift 2 ;;
        -t|--token) GITHUB_TOKEN="$2"; shift 2 ;;
        -b|--branch) GITHUB_BRANCH="$2"; shift 2 ;;
        -s|--stack-name) STACK_NAME="$2"; shift 2 ;;
        -e|--environment) ENVIRONMENT_NAME="$2"; shift 2 ;;
        --backend-count) BACKEND_DESIRED_COUNT="$2"; shift 2 ;;
        --frontend-count) FRONTEND_DESIRED_COUNT="$2"; shift 2 ;;
        --region) AWS_REGION="$2"; shift 2 ;;
        -h|--help) usage ;;
        *) print_error "Unknown option: $1"; usage ;;
    esac
done

# Validate required parameters
if [[ -z "$GITHUB_OWNER" ]] || [[ -z "$GITHUB_TOKEN" ]]; then
    print_error "GitHub owner and token are required"
    usage
fi

# Verify AWS CLI is installed
if ! command -v aws &> /dev/null; then
    print_error "AWS CLI is not installed. Please install it first."
    exit 1
fi

# Check AWS credentials
if ! aws sts get-caller-identity --region "$AWS_REGION" > /dev/null 2>&1; then
    print_error "AWS credentials are not configured. Run 'aws configure' first."
    exit 1
fi

print_info "Starting ECS deployment..."
print_info "Stack Name: $STACK_NAME"
print_info "GitHub Owner: $GITHUB_OWNER"
print_info "GitHub Repo: $GITHUB_REPO"
print_info "Environment: $ENVIRONMENT_NAME"
print_info "Region: $AWS_REGION"
print_info "Backend Tasks: $BACKEND_DESIRED_COUNT"
print_info "Frontend Tasks: $FRONTEND_DESIRED_COUNT"
echo ""

# Check if template exists
if [[ ! -f "cloudformation-ecs-cicd.yaml" ]]; then
    print_error "cloudformation-ecs-cicd.yaml not found in current directory"
    exit 1
fi

# Check if stack exists
STACK_EXISTS=$(aws cloudformation describe-stacks --stack-name "$STACK_NAME" --region "$AWS_REGION" 2>/dev/null || echo "")

if [[ -z "$STACK_EXISTS" ]]; then
    print_info "Creating new stack..."
    OPERATION="create-stack"
    WAIT_CONDITION="stack-create-complete"
else
    print_info "Updating existing stack..."
    OPERATION="update-stack"
    WAIT_CONDITION="stack-update-complete"
fi

# Deploy the stack
print_info "Deploying CloudFormation stack..."
aws cloudformation $OPERATION \
    --stack-name "$STACK_NAME" \
    --template-body file://cloudformation-ecs-cicd.yaml \
    --parameters \
        ParameterKey=GitHubToken,ParameterValue="$GITHUB_TOKEN" \
        ParameterKey=GitHubOwner,ParameterValue="$GITHUB_OWNER" \
        ParameterKey=GitHubRepo,ParameterValue="$GITHUB_REPO" \
        ParameterKey=GitHubBranch,ParameterValue="$GITHUB_BRANCH" \
        ParameterKey=EnvironmentName,ParameterValue="$ENVIRONMENT_NAME" \
        ParameterKey=BackendDesiredCount,ParameterValue="$BACKEND_DESIRED_COUNT" \
        ParameterKey=FrontendDesiredCount,ParameterValue="$FRONTEND_DESIRED_COUNT" \
    --capabilities CAPABILITY_IAM \
    --region "$AWS_REGION"

print_info "Waiting for stack operation to complete..."
print_warning "This may take 5-10 minutes..."

aws cloudformation wait $WAIT_CONDITION \
    --stack-name "$STACK_NAME" \
    --region "$AWS_REGION" 2>/dev/null || {
    print_warning "Stack operation in progress. Checking status..."
}

# Get stack status
STACK_STATUS=$(aws cloudformation describe-stacks \
    --stack-name "$STACK_NAME" \
    --region "$AWS_REGION" \
    --query 'Stacks[0].StackStatus' \
    --output text)

if [[ "$STACK_STATUS" == "CREATE_COMPLETE" ]] || [[ "$STACK_STATUS" == "UPDATE_COMPLETE" ]]; then
    print_info "Stack deployment successful!"
    echo ""
    print_info "Stack Outputs:"
    echo ""
    
    aws cloudformation describe-stacks \
        --stack-name "$STACK_NAME" \
        --region "$AWS_REGION" \
        --query 'Stacks[0].Outputs[*].[OutputKey,OutputValue]' \
        --output table
    
    echo ""
    print_info "Next steps:"
    echo "1. Make a commit and push to GitHub to trigger the CI/CD pipeline"
    echo "2. Monitor the pipeline in the AWS Console"
    echo "3. Access your application at the ALB endpoint above"
    echo ""
    print_info "Check logs with:"
    echo "  aws logs tail /ecs/${ENVIRONMENT_NAME} --follow --region ${AWS_REGION}"
    
else
    print_error "Stack deployment failed!"
    print_error "Stack Status: $STACK_STATUS"
    
    # Show stack events
    print_info "Recent stack events:"
    aws cloudformation describe-stack-events \
        --stack-name "$STACK_NAME" \
        --region "$AWS_REGION" \
        --query 'StackEvents[0:10].[Timestamp,ResourceStatus,ResourceType,LogicalResourceId,ResourceStatusReason]' \
        --output table
    
    exit 1
fi
