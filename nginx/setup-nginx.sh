#!/bin/bash

# Nginx + HTTPS 自动配置脚本
# 使用方法: sudo ./setup-nginx.sh your-domain.com

set -e

DOMAIN=${1:-""}
EMAIL=${2:-"admin@${DOMAIN}"}

if [ -z "$DOMAIN" ]; then
    echo "错误: 请提供域名"
    echo "用法: sudo $0 <domain> [email]"
    echo "示例: sudo $0 example.com admin@example.com"
    exit 1
fi

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查 root 权限
if [ "$EUID" -ne 0 ]; then 
    log_error "请使用 sudo 运行此脚本"
    exit 1
fi

log_info "开始配置 Nginx 和 HTTPS for $DOMAIN"

# 1. 检测操作系统
if [ -f /etc/os-release ]; then
    . /etc/os-release
    OS=$ID
else
    log_error "无法检测操作系统"
    exit 1
fi

log_info "检测到操作系统: $OS"

# 2. 安装 Nginx
if ! command -v nginx &> /dev/null; then
    log_info "安装 Nginx..."
    if [ "$OS" == "ubuntu" ] || [ "$OS" == "debian" ]; then
        apt update
        apt install -y nginx
    elif [ "$OS" == "centos" ] || [ "$OS" == "rhel" ]; then
        yum install -y epel-release
        yum install -y nginx
    else
        log_error "不支持的操作系统: $OS"
        exit 1
    fi
else
    log_info "Nginx 已安装"
fi

# 3. 安装 Certbot
if ! command -v certbot &> /dev/null; then
    log_info "安装 Certbot..."
    if [ "$OS" == "ubuntu" ] || [ "$OS" == "debian" ]; then
        apt install -y certbot python3-certbot-nginx
    elif [ "$OS" == "centos" ] || [ "$OS" == "rhel" ]; then
        yum install -y certbot python3-certbot-nginx
    fi
else
    log_info "Certbot 已安装"
fi

# 4. 创建 Nginx 配置目录（如果不存在）
NGINX_CONF_DIR="/etc/nginx/conf.d"
if [ ! -d "$NGINX_CONF_DIR" ]; then
    mkdir -p "$NGINX_CONF_DIR"
fi

# 5. 生成 Nginx 配置文件
log_info "生成 Nginx 配置文件..."
CONF_FILE="$NGINX_CONF_DIR/backend.conf"

# 检查配置文件是否已存在
if [ -f "$CONF_FILE" ]; then
    log_warn "配置文件已存在: $CONF_FILE"
    read -p "是否覆盖? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_info "跳过配置文件生成"
    else
        cp "$CONF_FILE" "${CONF_FILE}.backup.$(date +%Y%m%d_%H%M%S)"
    fi
fi

# 创建临时配置文件
cat > /tmp/backend.conf <<EOF
# HTTP 服务器 - 重定向到 HTTPS
server {
    listen 80;
    listen [::]:80;
    server_name ${DOMAIN} www.${DOMAIN};

    # Let's Encrypt 验证路径
    location /.well-known/acme-challenge/ {
        root /var/www/certbot;
    }

    # 重定向所有其他请求到 HTTPS
    location / {
        return 301 https://\$server_name\$request_uri;
    }
}

# HTTPS 服务器
server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name ${DOMAIN} www.${DOMAIN};

    # SSL 证书配置（将由 Certbot 自动配置）
    # ssl_certificate /etc/letsencrypt/live/${DOMAIN}/fullchain.pem;
    # ssl_certificate_key /etc/letsencrypt/live/${DOMAIN}/privkey.pem;

    # SSL 配置
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers 'ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384';
    ssl_prefer_server_ciphers off;
    ssl_session_cache shared:SSL:10m;
    ssl_session_timeout 10m;

    # 安全头
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;

    # 日志配置
    access_log /var/log/nginx/backend-access.log;
    error_log /var/log/nginx/backend-error.log;

    # 反向代理到后端服务
    location / {
        proxy_pass http://127.0.0.1:8080;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_set_header X-Forwarded-Host \$server_name;
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
    }
}
EOF

mv /tmp/backend.conf "$CONF_FILE"
log_info "配置文件已创建: $CONF_FILE"

# 6. 测试 Nginx 配置
log_info "测试 Nginx 配置..."
if nginx -t; then
    log_info "Nginx 配置测试通过"
else
    log_error "Nginx 配置测试失败"
    exit 1
fi

# 7. 启动 Nginx
log_info "启动 Nginx..."
systemctl start nginx
systemctl enable nginx

# 8. 配置防火墙
log_info "配置防火墙..."
if command -v ufw &> /dev/null; then
    ufw allow 'Nginx Full'
    ufw allow OpenSSH
    log_info "UFW 防火墙规则已添加"
elif command -v firewall-cmd &> /dev/null; then
    firewall-cmd --permanent --add-service=http
    firewall-cmd --permanent --add-service=https
    firewall-cmd --reload
    log_info "Firewalld 防火墙规则已添加"
else
    log_warn "未检测到防火墙管理工具，请手动配置防火墙"
fi

# 9. 获取 SSL 证书
log_info "获取 SSL 证书..."
if certbot --nginx -d "$DOMAIN" -d "www.$DOMAIN" --non-interactive --agree-tos --email "$EMAIL"; then
    log_info "SSL 证书获取成功"
else
    log_error "SSL 证书获取失败"
    log_warn "请检查:"
    log_warn "1. 域名 DNS 是否已指向此服务器"
    log_warn "2. 80 端口是否开放"
    log_warn "3. 域名是否正确"
    exit 1
fi

# 10. 测试证书续期
log_info "测试证书自动续期..."
if certbot renew --dry-run; then
    log_info "证书自动续期测试通过"
else
    log_warn "证书自动续期测试失败，请检查配置"
fi

# 11. 重启 Nginx
log_info "重启 Nginx..."
systemctl restart nginx

# 12. 验证配置
log_info "验证配置..."
sleep 2

if curl -s -o /dev/null -w "%{http_code}" "https://$DOMAIN" | grep -q "200\|301\|302"; then
    log_info "HTTPS 配置成功！"
else
    log_warn "HTTPS 可能未正确配置，请检查"
fi

log_info "配置完成！"
log_info "域名: https://$DOMAIN"
log_info "配置文件: $CONF_FILE"
log_info "日志文件: /var/log/nginx/backend-*.log"
log_info ""
log_info "下一步:"
log_info "1. 确保后端服务运行在 localhost:8080"
log_info "2. 测试 API: curl https://$DOMAIN/api/getUserInfo?code=test&corpId=test"
log_info "3. 查看日志: tail -f /var/log/nginx/backend-access.log"

