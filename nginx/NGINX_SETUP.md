# Nginx + HTTPS 配置指南

本指南将帮助您在生产环境中配置 Nginx 反向代理和 HTTPS。

## 前置要求

- 已部署的后端服务运行在 `localhost:8080`
- 拥有域名并已配置 DNS 指向服务器 IP
- 服务器 root 权限

## 步骤 1: 安装 Nginx

### Ubuntu/Debian

```bash
sudo apt update
sudo apt install nginx -y
```

### CentOS/RHEL

```bash
sudo yum install epel-release -y
sudo yum install nginx -y
```

### 启动并设置开机自启

```bash
sudo systemctl start nginx
sudo systemctl enable nginx
```

## 步骤 2: 配置 Nginx

### 2.1 复制配置文件

```bash
# 复制配置文件到 Nginx 配置目录
sudo cp nginx/backend.conf /etc/nginx/conf.d/backend.conf

# 或者如果使用 sites-available/sites-enabled 结构
sudo cp nginx/backend.conf /etc/nginx/sites-available/backend.conf
sudo ln -s /etc/nginx/sites-available/backend.conf /etc/nginx/sites-enabled/
```

### 2.2 修改配置文件

编辑配置文件，替换域名：

```bash
sudo nano /etc/nginx/conf.d/backend.conf
```

将 `your-domain.com` 替换为您的实际域名：

```nginx
server_name your-domain.com www.your-domain.com;
```

### 2.3 测试配置

```bash
sudo nginx -t
```

如果显示 `syntax is ok` 和 `test is successful`，说明配置正确。

## 步骤 3: 配置 SSL 证书（Let's Encrypt）

### 3.1 安装 Certbot

```bash
# Ubuntu/Debian
sudo apt install certbot python3-certbot-nginx -y

# CentOS/RHEL
sudo yum install certbot python3-certbot-nginx -y
```

### 3.2 获取 SSL 证书

**方法一：使用 Certbot Nginx 插件（推荐）**

```bash
sudo certbot --nginx -d your-domain.com -d www.your-domain.com
```

Certbot 会自动：
- 获取证书
- 配置 Nginx
- 设置自动续期

**方法二：手动配置**

```bash
# 1. 获取证书（仅证书，不修改配置）
sudo certbot certonly --nginx -d your-domain.com -d www.your-domain.com

# 2. 手动编辑 Nginx 配置文件，添加 SSL 配置
sudo nano /etc/nginx/conf.d/backend.conf
```

### 3.3 验证证书自动续期

```bash
# 测试续期
sudo certbot renew --dry-run

# 查看证书信息
sudo certbot certificates
```

## 步骤 4: 配置防火墙

### 使用 UFW (Ubuntu)

```bash
sudo ufw allow 'Nginx Full'
sudo ufw allow OpenSSH
sudo ufw enable
sudo ufw status
```

### 使用 firewalld (CentOS)

```bash
sudo firewall-cmd --permanent --add-service=http
sudo firewall-cmd --permanent --add-service=https
sudo firewall-cmd --reload
```

### 使用 iptables

```bash
sudo iptables -A INPUT -p tcp --dport 80 -j ACCEPT
sudo iptables -A INPUT -p tcp --dport 443 -j ACCEPT
sudo iptables-save > /etc/iptables/rules.v4
```

## 步骤 5: 重启 Nginx

```bash
sudo systemctl restart nginx
sudo systemctl status nginx
```

## 步骤 6: 验证配置

### 6.1 检查 HTTP 重定向

```bash
curl -I http://your-domain.com
```

应该返回 `301 Moved Permanently` 并重定向到 HTTPS。

### 6.2 检查 HTTPS 连接

```bash
curl -I https://your-domain.com
```

应该返回 `200 OK`。

### 6.3 测试 API 端点

```bash
curl https://your-domain.com/api/getUserInfo?code=test&corpId=test
```

### 6.4 SSL 测试

访问 [SSL Labs](https://www.ssllabs.com/ssltest/) 测试 SSL 配置：

```
https://www.ssllabs.com/ssltest/analyze.html?d=your-domain.com
```

## 高级配置

### 1. 限流配置

在 `server` 块中添加：

```nginx
# 限制请求速率
limit_req_zone $binary_remote_addr zone=api_limit:10m rate=10r/s;

location /api/ {
    limit_req zone=api_limit burst=20 nodelay;
    proxy_pass http://127.0.0.1:8080;
    # ... 其他代理配置
}
```

### 2. IP 白名单（管理端点）

```nginx
location /actuator/ {
    allow 192.168.1.0/24;  # 允许内网
    allow 10.0.0.0/8;      # 允许私有网络
    deny all;              # 拒绝其他所有
    
    proxy_pass http://127.0.0.1:8080;
    # ... 其他代理配置
}
```

### 3. 负载均衡（多实例）

```nginx
upstream backend_servers {
    least_conn;  # 最少连接算法
    server 127.0.0.1:8080 weight=1 max_fails=3 fail_timeout=30s;
    server 127.0.0.1:8081 weight=1 max_fails=3 fail_timeout=30s;
    keepalive 32;
}

server {
    # ...
    location / {
        proxy_pass http://backend_servers;
        # ... 其他代理配置
    }
}
```

### 4. 日志轮转

创建 `/etc/logrotate.d/nginx-backend`：

```
/var/log/nginx/backend-*.log {
    daily
    missingok
    rotate 52
    compress
    delaycompress
    notifempty
    create 0640 nginx adm
    sharedscripts
    postrotate
        [ -f /var/run/nginx.pid ] && kill -USR1 `cat /var/run/nginx.pid`
    endscript
}
```

## 故障排查

### 1. 检查 Nginx 状态

```bash
sudo systemctl status nginx
sudo nginx -t
```

### 2. 查看错误日志

```bash
sudo tail -f /var/log/nginx/error.log
sudo tail -f /var/log/nginx/backend-error.log
```

### 3. 检查端口占用

```bash
sudo netstat -tlnp | grep :80
sudo netstat -tlnp | grep :443
```

### 4. 检查后端服务

```bash
curl http://127.0.0.1:8080/actuator/health
```

### 5. 检查 SSL 证书

```bash
sudo certbot certificates
openssl s_client -connect your-domain.com:443 -servername your-domain.com
```

## 安全最佳实践

1. **定期更新 Nginx 和 Certbot**
   ```bash
   sudo apt update && sudo apt upgrade nginx certbot
   ```

2. **使用强 SSL 配置**
   - 仅使用 TLS 1.2 和 TLS 1.3
   - 禁用弱加密套件

3. **配置安全头**
   - 已在配置文件中包含

4. **限制请求大小**
   ```nginx
   client_max_body_size 10M;
   ```

5. **隐藏 Nginx 版本**
   在主配置文件中添加：
   ```nginx
   server_tokens off;
   ```

6. **定期检查证书过期**
   ```bash
   sudo certbot renew --dry-run
   ```

## 常见问题

### Q: 502 Bad Gateway

**原因：** 后端服务未运行或无法连接

**解决：**
```bash
# 检查后端服务
sudo systemctl status backend
curl http://127.0.0.1:8080/actuator/health
```

### Q: SSL 证书过期

**解决：**
```bash
# 手动续期
sudo certbot renew

# 重启 Nginx
sudo systemctl reload nginx
```

### Q: 无法访问健康检查端点

**原因：** IP 白名单限制

**解决：** 检查 Nginx 配置中的 `allow/deny` 规则

## 监控和维护

### 设置证书自动续期

Certbot 默认会创建 systemd timer，但可以手动验证：

```bash
sudo systemctl status certbot.timer
sudo systemctl list-timers | grep certbot
```

### 监控脚本示例

创建 `/usr/local/bin/check-ssl.sh`：

```bash
#!/bin/bash
DOMAIN="your-domain.com"
DAYS_BEFORE_EXPIRY=30

expiry_date=$(echo | openssl s_client -servername $DOMAIN -connect $DOMAIN:443 2>/dev/null | openssl x509 -noout -enddate | cut -d= -f2)
expiry_epoch=$(date -d "$expiry_date" +%s)
current_epoch=$(date +%s)
days_until_expiry=$(( ($expiry_epoch - $current_epoch) / 86400 ))

if [ $days_until_expiry -lt $DAYS_BEFORE_EXPIRY ]; then
    echo "警告: $DOMAIN 的 SSL 证书将在 $days_until_expiry 天后过期"
    # 发送告警通知
fi
```

添加到 crontab：

```bash
0 0 * * * /usr/local/bin/check-ssl.sh
```

## 参考资源

- [Nginx 官方文档](https://nginx.org/en/docs/)
- [Let's Encrypt 文档](https://letsencrypt.org/docs/)
- [Certbot 文档](https://certbot.eff.org/)
- [Mozilla SSL 配置生成器](https://ssl-config.mozilla.org/)

