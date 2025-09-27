#!/bin/bash

# Frappe Development Environment Start Script
# This script checks port availability and service readiness before starting

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Required ports for the project
REQUIRED_PORTS=(3306 6379 8000 8001 8002 8003 8004 8005 9000 9001 9002 9003 9004 9005)

# Service check timeout (seconds)
TIMEOUT=120

echo -e "${BLUE}🚀 Starting Frappe Development Environment${NC}"
echo "========================================"

# Function to check if a port is in use
check_port() {
    local port=$1
    if lsof -i :$port >/dev/null 2>&1; then
        return 0  # Port is in use
    else
        return 1  # Port is free
    fi
}

# Function to check all required ports
check_ports() {
    echo -e "${YELLOW}🔍 Checking port availability...${NC}"
    local ports_in_use=()
    
    for port in "${REQUIRED_PORTS[@]}"; do
        if check_port $port; then
            ports_in_use+=($port)
        fi
    done
    
    if [ ${#ports_in_use[@]} -gt 0 ]; then
        echo -e "${RED}❌ The following ports are already in use:${NC}"
        for port in "${ports_in_use[@]}"; do
            echo -e "${RED}   Port $port: $(lsof -i :$port | grep LISTEN | awk '{print $1}' | head -1)${NC}"
        done
        echo
        echo -e "${YELLOW}💡 To free up ports, you can:${NC}"
        echo "   1. Stop other Docker containers: docker stop \$(docker ps -q)"
        echo "   2. Kill specific processes: sudo lsof -ti:PORT | xargs kill -9"
        echo "   3. Restart your system"
        echo
        exit 1
    else
        echo -e "${GREEN}✅ All required ports are available${NC}"
    fi
}

# Function to wait for a service to be ready
wait_for_service() {
    local service_name=$1
    local check_command=$2
    local max_attempts=$((TIMEOUT / 5))
    local attempt=1
    
    echo -n "   Waiting for $service_name"
    
    while [ $attempt -le $max_attempts ]; do
        if eval "$check_command" >/dev/null 2>&1; then
            echo -e " ${GREEN}✅${NC}"
            return 0
        fi
        echo -n "."
        sleep 5
        ((attempt++))
    done
    
    echo -e " ${RED}❌ (timeout after ${TIMEOUT}s)${NC}"
    return 1
}

# Function to check service readiness
check_services() {
    echo -e "${YELLOW}🔍 Checking service readiness...${NC}"
    
    # Check MariaDB
    if ! wait_for_service "MariaDB" "docker-compose exec -T mariadb mysqladmin ping -h localhost -u root -p123"; then
        echo -e "${RED}❌ MariaDB failed to start${NC}"
        return 1
    fi
    
    # Check Redis Cache
    if ! wait_for_service "Redis Cache" "docker-compose exec -T redis-cache redis-cli ping"; then
        echo -e "${RED}❌ Redis Cache failed to start${NC}"
        return 1
    fi
    
    # Check Redis Queue
    if ! wait_for_service "Redis Queue" "docker-compose exec -T redis-queue redis-cli ping"; then
        echo -e "${RED}❌ Redis Queue failed to start${NC}"
        return 1
    fi
    
    # Check Redis Socket.IO
    if ! wait_for_service "Redis Socket.IO" "docker-compose exec -T redis-socketio redis-cli ping"; then
        echo -e "${RED}❌ Redis Socket.IO failed to start${NC}"
        return 1
    fi
    
    # Check Frappe container
    if ! wait_for_service "Frappe Container" "docker-compose exec -T frappe test -f /workspace/frappe-bench/sites/dev.localhost/site_config.json"; then
        echo -e "${RED}❌ Frappe initialization failed${NC}"
        return 1
    fi
    
    echo -e "${GREEN}✅ All services are ready!${NC}"
    return 0
}

# Function to show service status
show_status() {
    echo
    echo -e "${BLUE}📊 Service Status:${NC}"
    echo "=================="
    docker-compose ps
    echo
    echo -e "${BLUE}🌐 Access URLs:${NC}"
    echo "==============="
    echo "🔗 Frappe Desk: http://localhost:8000"
    echo "🔐 Login: Administrator / admin"
    echo "📁 Site: dev.localhost"
    echo
    echo -e "${BLUE}🛠  Development Commands:${NC}"
    echo "======================="
    echo "📦 Enter container: docker-compose exec frappe bash"
    echo "🔄 Restart services: docker-compose restart"
    echo "📜 View logs: docker-compose logs -f"
    echo "🛑 Stop services: docker-compose down"
    echo
}

# Main execution
main() {
    # Check if Docker is running
    if ! docker info >/dev/null 2>&1; then
        echo -e "${RED}❌ Docker is not running. Please start Docker Desktop.${NC}"
        exit 1
    fi
    
    # Check if docker-compose.yml exists
    if [ ! -f "docker-compose.yml" ]; then
        echo -e "${RED}❌ docker-compose.yml not found. Please run this script from the project root.${NC}"
        exit 1
    fi
    
    # Check ports
    check_ports
    
    # Start services
    echo -e "${YELLOW}🚀 Starting Docker Compose services...${NC}"
    if ! docker-compose up -d; then
        echo -e "${RED}❌ Failed to start Docker Compose services${NC}"
        exit 1
    fi
    
    # Check service readiness
    if check_services; then
        show_status
        echo -e "${GREEN}🎉 Frappe development environment is ready!${NC}"
    else
        echo -e "${RED}❌ Some services failed to start properly${NC}"
        echo -e "${YELLOW}💡 Check logs with: docker-compose logs${NC}"
        exit 1
    fi
}

# Run main function
main "$@"
