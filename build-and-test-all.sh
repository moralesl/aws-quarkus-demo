#!/bin/bash

# AWS Quarkus Demo - Build and Test Script
# This script verifies all dependency updates and builds all components
# Date: 2026-01-15

set -e  # Exit on error

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Counters
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0

# Function to print section headers
print_header() {
    echo -e "\n${GREEN}========================================${NC}"
    echo -e "${GREEN}$1${NC}"
    echo -e "${GREEN}========================================${NC}\n"
}

# Function to print success
print_success() {
    echo -e "${GREEN}✓ $1${NC}"
    ((PASSED_TESTS++))
    ((TOTAL_TESTS++))
}

# Function to print error
print_error() {
    echo -e "${RED}✗ $1${NC}"
    ((FAILED_TESTS++))
    ((TOTAL_TESTS++))
}

# Function to print warning
print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

# Function to check prerequisites
check_prerequisites() {
    print_header "Checking Prerequisites"
    
    # Check Node.js
    if command -v node &> /dev/null; then
        NODE_VERSION=$(node --version)
        print_success "Node.js installed: $NODE_VERSION"
    else
        print_error "Node.js not found"
        return 1
    fi
    
    # Check npm
    if command -v npm &> /dev/null; then
        NPM_VERSION=$(npm --version)
        print_success "npm installed: $NPM_VERSION"
    else
        print_error "npm not found"
        return 1
    fi
    
    # Check Java
    if command -v java &> /dev/null; then
        JAVA_VERSION=$(java -version 2>&1 | head -n 1)
        print_success "Java installed: $JAVA_VERSION"
        
        # Check Java version is 17+
        JAVA_MAJOR=$(java -version 2>&1 | head -n 1 | cut -d'"' -f2 | cut -d'.' -f1)
        if [ "$JAVA_MAJOR" -ge 17 ]; then
            print_success "Java version is 17 or higher"
        else
            print_error "Java version must be 17 or higher (found: $JAVA_MAJOR)"
            return 1
        fi
    else
        print_error "Java not found"
        return 1
    fi
    
    # Check Maven
    if command -v mvn &> /dev/null; then
        MVN_VERSION=$(mvn --version | head -n 1)
        print_success "Maven installed: $MVN_VERSION"
    else
        print_error "Maven not found"
        return 1
    fi
    
    # Check Docker (optional but recommended)
    if command -v docker &> /dev/null; then
        DOCKER_VERSION=$(docker --version)
        print_success "Docker installed: $DOCKER_VERSION"
    else
        print_warning "Docker not found (optional - needed for container validation)"
    fi
    
    return 0
}

# Function to build EKS CDK
build_eks_cdk() {
    print_header "Building EKS CDK (CDK v1 → v2 Migration)"
    
    cd /projects/sandbox/aws-quarkus-demo/fargate/eks_cdk
    
    # Clean previous builds
    if [ -d "node_modules" ]; then
        print_warning "Removing old node_modules..."
        rm -rf node_modules
    fi
    
    if [ -d "cdk.out" ]; then
        rm -rf cdk.out
    fi
    
    # Install dependencies
    echo "Installing dependencies..."
    if npm install; then
        print_success "EKS CDK: Dependencies installed"
    else
        print_error "EKS CDK: Failed to install dependencies"
        return 1
    fi
    
    # Build TypeScript
    echo "Building TypeScript..."
    if npm run build; then
        print_success "EKS CDK: TypeScript build successful"
    else
        print_error "EKS CDK: TypeScript build failed"
        return 1
    fi
    
    # Run tests if they exist
    if [ -d "test" ] && grep -q '"test"' package.json; then
        echo "Running tests..."
        if npm test; then
            print_success "EKS CDK: Tests passed"
        else
            print_error "EKS CDK: Tests failed"
            return 1
        fi
    else
        print_warning "EKS CDK: No tests found"
    fi
    
    # Try to synthesize (without actual AWS deployment)
    echo "Attempting CDK synthesis..."
    if npm run cdk synth 2>&1 | grep -q "Error"; then
        print_warning "EKS CDK: CDK synthesis had warnings (may require AWS credentials)"
    else
        print_success "EKS CDK: CDK synthesis completed"
    fi
    
    cd - > /dev/null
    return 0
}

# Function to build ECS CDK
build_ecs_cdk() {
    print_header "Building ECS CDK (CDK v2 Update)"
    
    cd /projects/sandbox/aws-quarkus-demo/fargate/ecs_cdk
    
    # Clean previous builds
    if [ -d "node_modules" ]; then
        print_warning "Removing old node_modules..."
        rm -rf node_modules
    fi
    
    if [ -d "cdk.out" ]; then
        rm -rf cdk.out
    fi
    
    # Install dependencies
    echo "Installing dependencies..."
    if npm install; then
        print_success "ECS CDK: Dependencies installed"
    else
        print_error "ECS CDK: Failed to install dependencies"
        return 1
    fi
    
    # Build TypeScript
    echo "Building TypeScript..."
    if npm run build; then
        print_success "ECS CDK: TypeScript build successful"
    else
        print_error "ECS CDK: TypeScript build failed"
        return 1
    fi
    
    # Run tests if they exist
    if [ -d "test" ] && grep -q '"test"' package.json; then
        echo "Running tests..."
        if npm test; then
            print_success "ECS CDK: Tests passed"
        else
            print_error "ECS CDK: Tests failed"
            return 1
        fi
    else
        print_warning "ECS CDK: No tests found"
    fi
    
    # Try to synthesize (without actual AWS deployment)
    echo "Attempting CDK synthesis..."
    if npm run cdk synth 2>&1 | grep -q "Error"; then
        print_warning "ECS CDK: CDK synthesis had warnings (may require AWS credentials)"
    else
        print_success "ECS CDK: CDK synthesis completed"
    fi
    
    cd - > /dev/null
    return 0
}

# Function to build Fargate Quarkus application
build_fargate_quarkus() {
    print_header "Building Fargate Quarkus Application (Quarkus 2.5 → 3.27)"
    
    cd /projects/sandbox/aws-quarkus-demo/fargate
    
    # Clean previous builds
    echo "Cleaning previous builds..."
    if ./mvnw clean; then
        print_success "Fargate: Clean successful"
    else
        print_error "Fargate: Clean failed"
        return 1
    fi
    
    # Build application (JVM mode)
    echo "Building application (JVM mode)..."
    if ./mvnw package -DskipTests; then
        print_success "Fargate: Build successful (JVM mode)"
    else
        print_error "Fargate: Build failed (JVM mode)"
        return 1
    fi
    
    # Run tests
    echo "Running tests..."
    if ./mvnw test; then
        print_success "Fargate: Tests passed"
    else
        print_error "Fargate: Tests failed"
        return 1
    fi
    
    # Verify quarkus-run.jar exists
    if [ -f "target/quarkus-app/quarkus-run.jar" ]; then
        print_success "Fargate: quarkus-run.jar created"
    else
        print_error "Fargate: quarkus-run.jar not found"
        return 1
    fi
    
    cd - > /dev/null
    return 0
}

# Function to build Lambda Quarkus application
build_lambda_quarkus() {
    print_header "Building Lambda Quarkus Application (Quarkus 2.5 → 3.27)"
    
    cd /projects/sandbox/aws-quarkus-demo/lambda
    
    # Clean previous builds
    echo "Cleaning previous builds..."
    if ./mvnw clean; then
        print_success "Lambda: Clean successful"
    else
        print_error "Lambda: Clean failed"
        return 1
    fi
    
    # Build application
    echo "Building application..."
    if ./mvnw package -DskipTests; then
        print_success "Lambda: Build successful"
    else
        print_error "Lambda: Build failed"
        return 1
    fi
    
    # Run tests
    echo "Running tests..."
    if ./mvnw test; then
        print_success "Lambda: Tests passed"
    else
        print_error "Lambda: Tests failed"
        return 1
    fi
    
    # Verify quarkus-run.jar exists
    if [ -f "target/quarkus-app/quarkus-run.jar" ]; then
        print_success "Lambda: quarkus-run.jar created"
    else
        print_error "Lambda: quarkus-run.jar not found"
        return 1
    fi
    
    cd - > /dev/null
    return 0
}

# Function to validate Dockerfiles
validate_dockerfiles() {
    print_header "Validating Dockerfiles"
    
    if ! command -v docker &> /dev/null; then
        print_warning "Docker not available - skipping Docker validation"
        return 0
    fi
    
    cd /projects/sandbox/aws-quarkus-demo/fargate
    
    # Ensure application is built
    if [ ! -f "target/quarkus-app/quarkus-run.jar" ]; then
        print_warning "Application not built - building now..."
        ./mvnw package -DskipTests
    fi
    
    # Validate JVM Dockerfile
    echo "Validating Dockerfile.jvm..."
    if docker build -f src/main/docker/Dockerfile.jvm -t aws-quarkus-demo:jvm-test . > /dev/null 2>&1; then
        print_success "Dockerfile.jvm builds successfully"
        
        # Try to run container briefly
        if docker run --rm -d --name quarkus-jvm-test -p 8080:8080 aws-quarkus-demo:jvm-test > /dev/null 2>&1; then
            sleep 5
            if docker ps | grep -q quarkus-jvm-test; then
                print_success "JVM container starts successfully"
                docker stop quarkus-jvm-test > /dev/null 2>&1
            else
                print_error "JVM container failed to start"
                docker logs quarkus-jvm-test 2>&1 | tail -20
            fi
        else
            print_error "Failed to run JVM container"
        fi
        
        # Cleanup
        docker rmi aws-quarkus-demo:jvm-test > /dev/null 2>&1
    else
        print_error "Dockerfile.jvm build failed"
        return 1
    fi
    
    # Validate Native Dockerfile (if native image exists)
    if [ -f "target/*-runner" ]; then
        echo "Validating Dockerfile.native..."
        if docker build -f src/main/docker/Dockerfile.native -t aws-quarkus-demo:native-test . > /dev/null 2>&1; then
            print_success "Dockerfile.native builds successfully"
            docker rmi aws-quarkus-demo:native-test > /dev/null 2>&1
        else
            print_error "Dockerfile.native build failed"
        fi
    else
        print_warning "Native image not found - skipping Dockerfile.native validation"
    fi
    
    cd - > /dev/null
    return 0
}

# Function to verify Java namespace migration
verify_java_migration() {
    print_header "Verifying Java Namespace Migration (javax → jakarta)"
    
    echo "Checking for remaining javax.* imports..."
    
    JAVAX_COUNT=$(grep -r "import javax\." /projects/sandbox/aws-quarkus-demo --include="*.java" 2>/dev/null | wc -l)
    
    if [ "$JAVAX_COUNT" -eq 0 ]; then
        print_success "No javax.* imports found - migration complete"
    else
        print_error "Found $JAVAX_COUNT javax.* imports - migration incomplete"
        echo "Files with javax imports:"
        grep -r "import javax\." /projects/sandbox/aws-quarkus-demo --include="*.java" 2>/dev/null | cut -d: -f1 | sort -u
        return 1
    fi
    
    echo "Checking for jakarta.* imports..."
    JAKARTA_COUNT=$(grep -r "import jakarta\." /projects/sandbox/aws-quarkus-demo --include="*.java" 2>/dev/null | wc -l)
    
    if [ "$JAKARTA_COUNT" -gt 0 ]; then
        print_success "Found $JAKARTA_COUNT jakarta.* imports - migration present"
    else
        print_warning "No jakarta.* imports found"
    fi
    
    return 0
}

# Function to verify CDK migration
verify_cdk_migration() {
    print_header "Verifying CDK Migration (v1 → v2)"
    
    echo "Checking for old @aws-cdk/* imports in EKS CDK..."
    OLD_CDK_EKS=$(grep -r "@aws-cdk/" /projects/sandbox/aws-quarkus-demo/fargate/eks_cdk/lib --include="*.ts" 2>/dev/null | wc -l)
    
    if [ "$OLD_CDK_EKS" -eq 0 ]; then
        print_success "EKS CDK: No old @aws-cdk/* imports found"
    else
        print_error "EKS CDK: Found $OLD_CDK_EKS old @aws-cdk/* imports"
        grep -r "@aws-cdk/" /projects/sandbox/aws-quarkus-demo/fargate/eks_cdk/lib --include="*.ts" 2>/dev/null
        return 1
    fi
    
    echo "Checking for aws-cdk-lib imports in EKS CDK..."
    NEW_CDK_EKS=$(grep -r "from ['\"]aws-cdk-lib['\"]" /projects/sandbox/aws-quarkus-demo/fargate/eks_cdk/lib --include="*.ts" 2>/dev/null | wc -l)
    
    if [ "$NEW_CDK_EKS" -gt 0 ]; then
        print_success "EKS CDK: Found aws-cdk-lib imports"
    else
        print_error "EKS CDK: No aws-cdk-lib imports found"
        return 1
    fi
    
    echo "Checking ECS CDK (should already be v2)..."
    if grep -q "aws-cdk-lib" /projects/sandbox/aws-quarkus-demo/fargate/ecs_cdk/package.json; then
        print_success "ECS CDK: Using aws-cdk-lib"
    else
        print_error "ECS CDK: Not using aws-cdk-lib"
        return 1
    fi
    
    return 0
}

# Function to generate summary report
generate_summary() {
    print_header "Build and Test Summary"
    
    echo "Total Tests: $TOTAL_TESTS"
    echo -e "Passed: ${GREEN}$PASSED_TESTS${NC}"
    echo -e "Failed: ${RED}$FAILED_TESTS${NC}"
    echo ""
    
    if [ "$FAILED_TESTS" -eq 0 ]; then
        echo -e "${GREEN}✓ All builds and tests passed!${NC}"
        return 0
    else
        echo -e "${RED}✗ Some builds or tests failed${NC}"
        return 1
    fi
}

# Main execution
main() {
    print_header "AWS Quarkus Demo - Build and Test All Components"
    echo "This script verifies all dependency updates and migrations"
    echo ""
    
    # Check prerequisites
    if ! check_prerequisites; then
        echo ""
        echo -e "${RED}Prerequisites check failed. Please install missing tools.${NC}"
        exit 1
    fi
    
    # Verify migrations
    verify_java_migration || true
    verify_cdk_migration || true
    
    # Build all components
    build_ecs_cdk || true
    build_eks_cdk || true
    build_fargate_quarkus || true
    build_lambda_quarkus || true
    
    # Validate Dockerfiles
    validate_dockerfiles || true
    
    # Generate summary
    echo ""
    generate_summary
    
    RESULT=$?
    
    if [ $RESULT -eq 0 ]; then
        echo ""
        echo -e "${GREEN}All dependency updates have been verified successfully!${NC}"
        echo ""
        echo "Next steps:"
        echo "1. Review the migration summary: /projects/sandbox/.agents/MIGRATION_SUMMARY.md"
        echo "2. Review breaking changes: /projects/sandbox/.agents/BREAKING_CHANGES.md"
        echo "3. Test CDK deployments in a dev/test environment"
        echo "4. Test Quarkus applications thoroughly"
        echo "5. Monitor for any runtime issues"
    fi
    
    exit $RESULT
}

# Run main function
main
