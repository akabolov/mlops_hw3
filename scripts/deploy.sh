#!/usr/bin/env bash

# ========================================
# Deployment Script
# ========================================
# Автоматический деплой новой версии с health check и откатом

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

# Цвета
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Функция для uppercase (совместимость с Bash 3)
to_upper() {
    echo "$1" | tr '[:lower:]' '[:upper:]'
}

log_info() { printf "${BLUE}[INFO]${NC} %s\n" "$1"; }
log_success() { printf "${GREEN}[SUCCESS]${NC} %s\n" "$1"; }
log_warning() { printf "${YELLOW}[WARNING]${NC} %s\n" "$1"; }
log_error() { printf "${RED}[ERROR]${NC} %s\n" "$1"; }

# Параметры
NEW_VERSION="${1:-v1.1.0}"
HEALTH_CHECK_RETRIES=10
HEALTH_CHECK_INTERVAL=3

cd "$PROJECT_DIR"

# Определить неактивное окружение
get_inactive_env() {
    local current=$(docker exec nginx-lb cat /etc/nginx/nginx.conf 2>/dev/null | grep -o "routing to [A-Z]*" | awk '{print $3}' | tr '[:upper:]' '[:lower:]')
    if [[ "$current" == "blue" ]]; then
        echo "green"
    else
        echo "blue"
    fi
}

# Health check
health_check() {
    local port=$1
    local retry=0
    
    while [ $retry -lt $HEALTH_CHECK_RETRIES ]; do
        local response=$(curl -s "http://localhost:$port/health" 2>/dev/null)
        local status=$(echo "$response" | grep -o '"status":"[^"]*"' | cut -d'"' -f4)
        
        if [[ "$status" == "ok" ]]; then
            return 0
        fi
        
        retry=$((retry + 1))
        log_warning "Health check attempt $retry/$HEALTH_CHECK_RETRIES..."
        sleep $HEALTH_CHECK_INTERVAL
    done
    
    return 1
}

# Основной деплой
deploy() {
    local inactive_env=$(get_inactive_env)
    local inactive_env_upper=$(to_upper "$inactive_env")
    local service_name="ml-service-${inactive_env}"
    local port
    
    if [ "$inactive_env" = "blue" ]; then
        port=8081
    else
        port=8082
    fi
    
    log_info "=========================================="
    log_info "Starting deployment of version $NEW_VERSION"
    log_info "Target environment: ${inactive_env_upper}"
    log_info "=========================================="
    
    # 1. Пересобираем образ для неактивного окружения
    log_info "Step 1: Building new image..."
    docker compose build --build-arg MODEL_VERSION=$NEW_VERSION $service_name
    
    # 2. Обновляем переменную окружения и перезапускаем контейнер
    log_info "Step 2: Updating service..."
    MODEL_VERSION=$NEW_VERSION docker compose up -d $service_name
    
    # 3. Ждем запуска
    log_info "Step 3: Waiting for service to start..."
    sleep 5
    
    # 4. Проверяем health
    log_info "Step 4: Running health checks..."
    if ! health_check $port; then
        log_error "Health check failed for $inactive_env!"
        log_error "Deployment aborted. Rolling back..."
        docker compose restart $service_name
        exit 1
    fi
    
    # 5. Проверяем версию
    local deployed_version=$(curl -s "http://localhost:$port/health" | grep -o '"version":"[^"]*"' | cut -d'"' -f4)
    log_info "Deployed version: $deployed_version"
    
    if [[ "$deployed_version" != "$NEW_VERSION" ]]; then
        log_warning "Version mismatch! Expected: $NEW_VERSION, Got: $deployed_version"
    fi
    
    # 6. Переключаем трафик
    log_info "Step 5: Switching traffic to ${inactive_env_upper}..."
    "$SCRIPT_DIR/switch.sh" $inactive_env
    
    # 7. Финальная проверка
    log_info "Step 6: Final verification..."
    sleep 2
    
    local main_version=$(curl -s "http://localhost/health" | grep -o '"version":"[^"]*"' | cut -d'"' -f4)
    
    if [[ "$main_version" == "$NEW_VERSION" ]]; then
        log_success "=========================================="
        log_success "Deployment completed successfully!"
        log_success "Version $NEW_VERSION is now live"
        log_success "=========================================="
    else
        log_error "Deployment verification failed!"
        log_error "Expected: $NEW_VERSION, Got: $main_version"
        exit 1
    fi
}

# Показать справку
show_help() {
    echo ""
    echo "Deployment Script"
    echo ""
    echo "Usage: $0 [version]"
    echo ""
    echo "Arguments:"
    echo "  version  - Version to deploy (default: v1.1.0)"
    echo ""
    echo "Examples:"
    echo "  $0 v1.1.0    # Deploy version 1.1.0"
    echo "  $0 v2.0.0    # Deploy version 2.0.0"
    echo ""
}

case "${1:-}" in
    help|--help|-h)
        show_help
        ;;
    *)
        deploy
        ;;
esac
