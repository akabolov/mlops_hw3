#!/usr/bin/env bash

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
NGINX_CONTAINER="nginx-lb"
NGINX_DIR="$PROJECT_DIR/nginx"

# Функция для uppercase (совместимость с Bash 3)
to_upper() {
    echo "$1" | tr '[:lower:]' '[:upper:]'
}

get_current_env() {
    if [ -f "$NGINX_DIR/active.conf" ]; then
        local current_config=$(grep -o "routing to [A-Z]*" "$NGINX_DIR/active.conf" 2>/dev/null | awk '{print $3}')
        if [ "$current_config" = "BLUE" ]; then
            echo "blue"
        elif [ "$current_config" = "GREEN" ]; then
            echo "green"
        else
            echo "unknown"
        fi
    else
        echo "unknown"
    fi
}

check_health() {
    local service=$1
    local max_retries=10
    local retry=0
    
    echo "[INFO] Checking health of $service..."
    
    while [ $retry -lt $max_retries ]; do
        local health=$(curl -s "http://localhost/health" 2>/dev/null | grep -o '"status":"[^"]*"' | cut -d'"' -f4)
        if [ "$health" = "ok" ]; then
            echo "[SUCCESS] $service is healthy"
            return 0
        fi
        retry=$((retry + 1))
        echo "[WARNING] Health check attempt $retry/$max_retries failed, retrying..."
        sleep 2
    done
    
    echo "[ERROR] $service health check failed"
    return 1
}

switch_to_blue() {
    echo "[INFO] Switching traffic to BLUE environment..."
    
    if ! docker ps | grep -q "ml-service-blue"; then
        echo "[ERROR] Blue service is not running!"
        exit 1
    fi
    
    # Копируем конфиг на хосте
    cp "$NGINX_DIR/nginx.blue.conf" "$NGINX_DIR/active.conf"
    
    # Перезагружаем nginx
    docker exec $NGINX_CONTAINER nginx -s reload
    sleep 2
    
    if check_health "blue"; then
        echo "[SUCCESS] Successfully switched to BLUE environment"
    else
        echo "[ERROR] Switch to BLUE failed!"
        exit 1
    fi
}

switch_to_green() {
    echo "[INFO] Switching traffic to GREEN environment..."
    
    if ! docker ps | grep -q "ml-service-green"; then
        echo "[ERROR] Green service is not running!"
        exit 1
    fi
    
    # Копируем конфиг на хосте
    cp "$NGINX_DIR/nginx.green.conf" "$NGINX_DIR/active.conf"
    
    # Перезагружаем nginx
    docker exec $NGINX_CONTAINER nginx -s reload
    sleep 2
    
    if check_health "green"; then
        echo "[SUCCESS] Successfully switched to GREEN environment"
    else
        echo "[ERROR] Switch to GREEN failed! Rolling back to BLUE..."
        switch_to_blue
        exit 1
    fi
}

show_status() {
    echo ""
    echo "=========================================="
    echo "       Blue-Green Deployment Status      "
    echo "=========================================="
    echo ""
    
    local current=$(get_current_env)
    local current_upper=$(to_upper "$current")
    echo "Current active environment: $current_upper"
    echo ""
    
    echo "Services status:"
    echo "----------------"
    
    if docker ps | grep -q "ml-service-blue"; then
        local blue_version=$(curl -s http://localhost:8081/health 2>/dev/null | grep -o '"version":"[^"]*"' | cut -d'"' -f4 || echo "N/A")
        echo "  BLUE:  Running (version: $blue_version)"
    else
        echo "  BLUE:  Not running"
    fi
    
    if docker ps | grep -q "ml-service-green"; then
        local green_version=$(curl -s http://localhost:8082/health 2>/dev/null | grep -o '"version":"[^"]*"' | cut -d'"' -f4 || echo "N/A")
        echo "  GREEN: Running (version: $green_version)"
    else
        echo "  GREEN: Not running"
    fi
    
    echo ""
    echo "Endpoints:"
    echo "----------"
    echo "  Main (via nginx):  http://localhost/health"
    echo "  Blue direct:       http://localhost:8081/health"
    echo "  Green direct:      http://localhost:8082/health"
    echo ""
}

rollback() {
    local current=$(get_current_env)
    echo "[WARNING] Rolling back from $current..."
    
    if [ "$current" = "green" ]; then
        switch_to_blue
    else
        switch_to_green
    fi
}

case "${1:-status}" in
    blue)
        switch_to_blue
        show_status
        ;;
    green)
        switch_to_green
        show_status
        ;;
    status)
        show_status
        ;;
    rollback)
        rollback
        show_status
        ;;
    *)
        echo "Usage: $0 {blue|green|status|rollback}"
        exit 1
        ;;
esac
