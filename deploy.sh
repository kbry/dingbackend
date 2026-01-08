#!/bin/bash

# 部署脚本
# 使用方法: ./deploy.sh [环境] [操作]
# 示例: ./deploy.sh prod start

set -e

ENV=${1:-prod}
ACTION=${2:-start}
APP_NAME="backend"
JAR_FILE="target/backend-0.0.1-SNAPSHOT.jar"
SERVICE_NAME="${APP_NAME}"
LOG_DIR="/var/log/${APP_NAME}"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查 Java 环境
check_java() {
    if ! command -v java &> /dev/null; then
        log_error "Java 未安装，请先安装 Java 17 或更高版本"
        exit 1
    fi
    
    JAVA_VERSION=$(java -version 2>&1 | awk -F '"' '/version/ {print $2}' | cut -d'.' -f1)
    if [ "$JAVA_VERSION" -lt 17 ]; then
        log_error "Java 版本过低，需要 Java 17 或更高版本"
        exit 1
    fi
    
    log_info "Java 版本检查通过: $(java -version 2>&1 | head -n 1)"
}

# 检查环境变量
check_env() {
    if [ -z "$DINGTALK_CLIENT_ID" ]; then
        log_error "环境变量 DINGTALK_CLIENT_ID 未设置"
        exit 1
    fi
    
    if [ -z "$DINGTALK_CLIENT_SECRET" ]; then
        log_error "环境变量 DINGTALK_CLIENT_SECRET 未设置"
        exit 1
    fi
    
    log_info "环境变量检查通过"
}

# 构建应用
build() {
    log_info "开始构建应用..."
    
    if ! command -v mvn &> /dev/null; then
        log_error "Maven 未安装，请先安装 Maven"
        exit 1
    fi
    
    mvn clean package -DskipTests
    log_info "构建完成: $JAR_FILE"
}

# 创建日志目录
create_log_dir() {
    if [ ! -d "$LOG_DIR" ]; then
        log_info "创建日志目录: $LOG_DIR"
        sudo mkdir -p "$LOG_DIR"
        sudo chown $USER:$USER "$LOG_DIR"
    fi
}

# 启动应用
start() {
    log_info "启动应用..."
    
    if [ ! -f "$JAR_FILE" ]; then
        log_error "JAR 文件不存在: $JAR_FILE"
        log_info "正在构建应用..."
        build
    fi
    
    create_log_dir
    check_env
    
    export SPRING_PROFILES_ACTIVE=$ENV
    
    nohup java -Xms512m -Xmx1024m \
        -XX:+UseG1GC \
        -XX:MaxGCPauseMillis=200 \
        -jar "$JAR_FILE" \
        > "$LOG_DIR/startup.log" 2>&1 &
    
    PID=$!
    echo $PID > "${APP_NAME}.pid"
    log_info "应用已启动，PID: $PID"
    log_info "日志文件: $LOG_DIR/application.log"
}

# 停止应用
stop() {
    log_info "停止应用..."
    
    if [ -f "${APP_NAME}.pid" ]; then
        PID=$(cat "${APP_NAME}.pid")
        if ps -p $PID > /dev/null 2>&1; then
            kill $PID
            log_info "应用已停止，PID: $PID"
        else
            log_warn "进程不存在: $PID"
        fi
        rm -f "${APP_NAME}.pid"
    else
        log_warn "PID 文件不存在，尝试查找进程..."
        PID=$(pgrep -f "$JAR_FILE" || true)
        if [ -n "$PID" ]; then
            kill $PID
            log_info "应用已停止，PID: $PID"
        else
            log_warn "未找到运行中的应用"
        fi
    fi
}

# 重启应用
restart() {
    log_info "重启应用..."
    stop
    sleep 2
    start
}

# 查看状态
status() {
    if [ -f "${APP_NAME}.pid" ]; then
        PID=$(cat "${APP_NAME}.pid")
        if ps -p $PID > /dev/null 2>&1; then
            log_info "应用运行中，PID: $PID"
            ps -p $PID -o pid,ppid,cmd,%mem,%cpu
        else
            log_warn "应用未运行（PID 文件存在但进程不存在）"
        fi
    else
        PID=$(pgrep -f "$JAR_FILE" || true)
        if [ -n "$PID" ]; then
            log_info "应用运行中，PID: $PID"
            ps -p $PID -o pid,ppid,cmd,%mem,%cpu
        else
            log_warn "应用未运行"
        fi
    fi
}

# 查看日志
logs() {
    if [ -f "$LOG_DIR/application.log" ]; then
        tail -f "$LOG_DIR/application.log"
    else
        log_warn "日志文件不存在: $LOG_DIR/application.log"
    fi
}

# 主函数
main() {
    case $ACTION in
        build)
            check_java
            build
            ;;
        start)
            check_java
            start
            ;;
        stop)
            stop
            ;;
        restart)
            check_java
            restart
            ;;
        status)
            status
            ;;
        logs)
            logs
            ;;
        *)
            echo "用法: $0 [环境] [操作]"
            echo ""
            echo "环境:"
            echo "  prod  - 生产环境（默认）"
            echo ""
            echo "操作:"
            echo "  build   - 构建应用"
            echo "  start   - 启动应用（默认）"
            echo "  stop    - 停止应用"
            echo "  restart - 重启应用"
            echo "  status  - 查看状态"
            echo "  logs    - 查看日志"
            echo ""
            echo "示例:"
            echo "  $0 prod build"
            echo "  $0 prod start"
            echo "  $0 prod restart"
            exit 1
            ;;
    esac
}

main

