# 部署指南

本文档说明如何将后端服务部署到线上环境。

## 前置要求

- Java 17 或更高版本
- Maven 3.6+
- Docker 和 Docker Compose（可选，用于容器化部署）
- 服务器：Linux/Unix 系统

## 部署方式

### 方式一：传统部署（JAR包）

#### 1. 构建应用

```bash
# 在项目根目录执行
mvn clean package -DskipTests
```

构建完成后，JAR文件位于：`target/backend-0.0.1-SNAPSHOT.jar`

#### 2. 配置环境变量

在生产服务器上设置以下环境变量：

```bash
export SPRING_PROFILES_ACTIVE=prod
export DINGTALK_CLIENT_ID=your_client_id
export DINGTALK_CLIENT_SECRET=your_client_secret
export SERVER_PORT=8080
```

#### 3. 运行应用

```bash
java -jar target/backend-0.0.1-SNAPSHOT.jar
```

#### 4. 使用 systemd 管理服务（推荐）

创建服务文件 `/etc/systemd/system/backend.service`：

```ini
[Unit]
Description=Backend Spring Boot Application
After=network.target

[Service]
Type=simple
User=your-user
WorkingDirectory=/path/to/backend
Environment="SPRING_PROFILES_ACTIVE=prod"
Environment="DINGTALK_CLIENT_ID=your_client_id"
Environment="DINGTALK_CLIENT_SECRET=your_client_secret"
Environment="SERVER_PORT=8080"
ExecStart=/usr/bin/java -jar /path/to/backend/target/backend-0.0.1-SNAPSHOT.jar
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
```

启动服务：

```bash
sudo systemctl daemon-reload
sudo systemctl enable backend
sudo systemctl start backend
sudo systemctl status backend
```

### 方式二：Docker 部署

#### 1. 构建 Docker 镜像

```bash
docker build -t backend-app:latest .
```

#### 2. 运行容器

```bash
docker run -d \
  --name backend-app \
  -p 8080:8080 \
  -e SPRING_PROFILES_ACTIVE=prod \
  -e DINGTALK_CLIENT_ID=your_client_id \
  -e DINGTALK_CLIENT_SECRET=your_client_secret \
  -v $(pwd)/logs:/var/log/backend \
  --restart unless-stopped \
  backend-app:latest
```

#### 3. 使用 Docker Compose（推荐）

创建 `.env` 文件：

```bash
DINGTALK_CLIENT_ID=your_client_id
DINGTALK_CLIENT_SECRET=your_client_secret
```

启动服务：

```bash
docker-compose up -d
```

查看日志：

```bash
docker-compose logs -f
```

### 方式三：云平台部署

#### 阿里云 ECS / 腾讯云 CVM

1. 上传 JAR 文件到服务器
2. 配置环境变量
3. 使用 systemd 或 supervisor 管理服务
4. 配置 Nginx 反向代理（可选）

#### 阿里云容器服务 ACK / 腾讯云 TKE

1. 构建 Docker 镜像并推送到镜像仓库
2. 在 Kubernetes 中创建 Deployment 和 Service
3. 配置 ConfigMap 和 Secret 存储敏感信息

#### 其他云平台

- **Heroku**: 使用 `Procfile` 和 Git 部署
- **AWS Elastic Beanstalk**: 上传 JAR 或使用 Docker
- **Google Cloud Run**: 使用 Docker 容器

## 安全配置

### 1. 敏感信息管理

**重要：** 永远不要将敏感信息（如 `clientSecret`）提交到代码仓库！

- 使用环境变量
- 使用云平台的密钥管理服务（如 AWS Secrets Manager、阿里云 KMS）
- 使用配置文件但确保文件权限正确（`chmod 600`）

### 2. 防火墙配置

```bash
# 只开放必要端口
sudo ufw allow 8080/tcp
sudo ufw enable
```

### 3. Nginx 反向代理 + HTTPS（推荐）

#### 快速配置（自动脚本）

使用提供的自动配置脚本：

```bash
# 1. 确保域名 DNS 已指向服务器 IP
# 2. 运行配置脚本
sudo ./nginx/setup-nginx.sh your-domain.com admin@your-domain.com
```

脚本会自动：

- 安装 Nginx 和 Certbot
- 生成配置文件
- 获取 SSL 证书
- 配置防火墙
- 设置自动续期

#### 手动配置

详细的手动配置步骤请参考：[Nginx + HTTPS 配置指南](./nginx/NGINX_SETUP.md)

**快速步骤：**

1. **安装 Nginx 和 Certbot**

   ```bash
   # Ubuntu/Debian
   sudo apt install nginx certbot python3-certbot-nginx -y

   # CentOS/RHEL
   sudo yum install nginx certbot python3-certbot-nginx -y
   ```

2. **复制配置文件**

   ```bash
   sudo cp nginx/backend.conf /etc/nginx/conf.d/backend.conf
   sudo nano /etc/nginx/conf.d/backend.conf  # 修改域名
   ```

3. **获取 SSL 证书**

   ```bash
   sudo certbot --nginx -d your-domain.com -d www.your-domain.com
   ```

4. **重启 Nginx**
   ```bash
   sudo systemctl restart nginx
   ```

**配置文件位置：**

- Nginx 配置模板：`nginx/backend.conf`
- 详细文档：`nginx/NGINX_SETUP.md`

## 监控和日志

### 1. 日志管理

- 日志文件位置：`/var/log/backend/application.log`
- 使用 `logrotate` 管理日志轮转
- 考虑使用 ELK Stack 或云日志服务

### 2. 健康检查

如果添加了 Spring Boot Actuator，可以访问：

```
http://your-server:8080/actuator/health
```

### 3. 监控指标

建议集成：

- Prometheus + Grafana
- 云平台监控服务（如阿里云云监控）

## 性能优化

### JVM 参数调优

```bash
java -Xms512m -Xmx1024m \
     -XX:+UseG1GC \
     -XX:MaxGCPauseMillis=200 \
     -jar backend-0.0.1-SNAPSHOT.jar
```

### 数据库连接池（如果使用）

在 `application-prod.properties` 中配置连接池参数。

## 部署检查清单

- [ ] 代码已通过测试
- [ ] 环境变量已配置
- [ ] 敏感信息已从代码中移除
- [ ] 防火墙规则已配置
- [ ] 日志目录已创建并有写权限
- [ ] 服务已设置为开机自启
- [ ] 健康检查端点可访问
- [ ] 监控和告警已配置
- [ ] 备份和恢复策略已制定

## 故障排查

### 查看日志

```bash
# systemd 服务日志
sudo journalctl -u backend -f

# Docker 容器日志
docker logs -f backend-app

# 应用日志
tail -f /var/log/backend/application.log
```

### 常见问题

1. **端口被占用**

   ```bash
   sudo lsof -i :8080
   sudo kill -9 <PID>
   ```

2. **权限问题**

   ```bash
   sudo chown -R user:user /var/log/backend
   ```

3. **内存不足**
   - 调整 JVM 堆内存大小
   - 检查服务器资源使用情况

## 回滚策略

1. 保留之前版本的 JAR 文件
2. 使用版本标签管理 Docker 镜像
3. 准备快速回滚脚本

## 联系支持

如遇问题，请检查：

1. 应用日志
2. 系统资源使用情况
3. 网络连接状态
4. 钉钉 API 配置是否正确
