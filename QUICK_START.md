# 快速部署指南

## 快速开始（3步部署）

### 1. 设置环境变量

```bash
export DINGTALK_CLIENT_ID=your_client_id
export DINGTALK_CLIENT_SECRET=your_client_secret
export SPRING_PROFILES_ACTIVE=prod
```

### 2. 构建应用

```bash
./deploy.sh prod build
```

或者使用 Maven：

```bash
mvn clean package -DskipTests
```

### 3. 启动应用

```bash
./deploy.sh prod start
```

或者直接运行：

```bash
java -jar target/backend-0.0.1-SNAPSHOT.jar
```

## Docker 快速部署

### 1. 设置环境变量

创建 `.env` 文件：

```bash
cp .env.example .env
# 编辑 .env 文件，填入实际值
```

### 2. 启动服务

```bash
docker-compose up -d
```

### 3. 查看日志

```bash
docker-compose logs -f
```

## 验证部署

访问健康检查端点：

```bash
curl http://localhost:8080/actuator/health
```

测试 API：

```bash
curl "http://localhost:8080/api/getUserInfo?code=YOUR_CODE&corpId=YOUR_CORP_ID"
```

## 常用命令

```bash
# 查看状态
./deploy.sh prod status

# 查看日志
./deploy.sh prod logs

# 重启服务
./deploy.sh prod restart

# 停止服务
./deploy.sh prod stop
```

## 注意事项

⚠️ **重要安全提示：**

1. **永远不要**将敏感信息（clientSecret）提交到代码仓库
2. 使用环境变量或密钥管理服务存储敏感信息
3. 生产环境建议使用 HTTPS
4. 配置防火墙规则，只开放必要端口

更多详细信息请参考 [DEPLOYMENT.md](./DEPLOYMENT.md)

