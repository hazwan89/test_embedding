# Deployment Guide

## Local Development

### Prerequisites
- Docker & Docker Compose installed
- OpenSSL for certificate generation (already done)
- Python 3.11+ (optional, for local testing)

### Start Services

```bash
cd /srv/local_run
docker-compose up --build
```

Check logs:
```bash
docker-compose logs -f gateway
```

### Generate Test Keys

```bash
./generate_key.sh client1
./generate_key.sh client2
```

View keys:
```bash
cat keys.json
```

### Test the API

```bash
./test_api.sh "PASSWORD_FROM_KEYS_JSON" "Your text here" "minilm"
```

Example:
```bash
./test_api.sh "OqO0J87jvBHt9PG8DdOPpfhxcDk67Af" "Hello, AI!" "minilm"
```

## Docker Compose Cheat Sheet

```bash
# Start all services (detached)
docker-compose up -d

# View logs
docker-compose logs -f          # All services
docker-compose logs -f gateway  # Specific service

# Stop all services
docker-compose down

# Rebuild and restart
docker-compose up --build -d

# Remove volumes (cleanup)
docker-compose down -v

# View running containers
docker-compose ps

# Execute command in container
docker-compose exec gateway bash
docker-compose exec embedding_minilm bash

# View environment variables
docker-compose exec gateway env | grep JWT
```

## Production Deployment

### 1. SSL/TLS Certificates

**Using Let's Encrypt with Certbot:**

```bash
# Install certbot
sudo apt-get install certbot python3-certbot-nginx

# Generate certificate (replace with your domain)
sudo certbot certonly --standalone -d api.example.com -d www.api.example.com

# Certificates stored in /etc/letsencrypt/live/api.example.com/
# Copy to your deployment directory
sudo cp /etc/letsencrypt/live/api.example.com/fullchain.pem certs/cert.pem
sudo cp /etc/letsencrypt/live/api.example.com/privkey.pem certs/key.pem
sudo chown $(whoami):$(whoami) certs/*
```

**Auto-renewal with systemd timer:**
```bash
sudo systemctl enable certbot-renew.timer
sudo systemctl start certbot-renew.timer
```

### 2. Environment Configuration

Create `.env` file:
```bash
# Generate a strong secret
python3 -c "import secrets; print(secrets.token_urlsafe(32))" > JWT_SECRET.txt

# Create .env
cat > .env << EOF
JWT_SECRET=$(cat JWT_SECRET.txt)
LOG_FILE=/app/logs/usage.md
EOF

# Secure the file
chmod 600 .env
```

### 3. Nginx Configuration

Update `nginx.conf` for your domain:
```nginx
server {
    listen 443 ssl http2;
    server_name api.example.com;

    ssl_certificate /etc/nginx/certs/cert.pem;
    ssl_certificate_key /etc/nginx/certs/key.pem;
    
    # ... rest of config
}
```

### 4. Backup Strategy

```bash
# Backup keys.json daily
0 2 * * * cp /srv/local_run/keys.json /backup/keys.$(date +\%Y\%m\%d).json

# Archive usage.md monthly
0 0 1 * * mv /srv/local_run/usage.md /archive/usage.$(date +\%Y\%m).md && touch /srv/local_run/usage.md
```

### 5. Monitoring

**Check service health:**
```bash
curl -s https://api.example.com/health | jq .
```

**Monitor logs:**
```bash
docker-compose logs --tail 100 gateway
tail -f logs/usage.md
```

**Set up log rotation** (`/etc/logrotate.d/embedding-gateway`):
```
/srv/local_run/logs/*.md {
    daily
    rotate 30
    compress
    missingok
    notifempty
    create 0640 appuser appuser
}
```

### 6. Firewall Rules (Linux)

```bash
# Allow HTTPS only
sudo ufw allow 443/tcp
sudo ufw allow 80/tcp  # For Let's Encrypt renewal
sudo ufw deny 22/tcp   # Restrict SSH if needed
sudo ufw enable
```

### 7. Deploy with Docker Compose

```bash
# Pull latest code
cd /srv/local_run
git pull origin main

# Rebuild and restart
docker-compose up --build -d

# Verify
docker-compose ps
curl -s https://api.example.com/health -k | jq .
```

### 8. Systemd Service File

Create `/etc/systemd/system/embedding-gateway.service`:
```ini
[Unit]
Description=Embedding Gateway API
After=docker.service
Requires=docker.service

[Service]
Type=simple
WorkingDirectory=/srv/local_run
ExecStart=/usr/bin/docker-compose up
ExecStop=/usr/bin/docker-compose down
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
```

Enable and start:
```bash
sudo systemctl daemon-reload
sudo systemctl enable embedding-gateway
sudo systemctl start embedding-gateway
sudo systemctl status embedding-gateway
```

## Scaling Considerations

### Horizontal Scaling
- Multiple gateway replicas behind load balancer
- Each replica reads from shared `keys.json`
- Each replica writes to shared `usage.md` (with log rotation)

### Load Balancing
```bash
# Add multiple gateway instances
gateway_1:
  build: .
  expose: [8000]
  networks: [embedding_network]

gateway_2:
  build: .
  expose: [8000]
  networks: [embedding_network]

# Update nginx upstream
upstream gateway {
    server gateway_1:8000;
    server gateway_2:8000;
}
```

### Performance Tuning

**Uvicorn workers:**
```bash
# In docker-compose.yml
command: uvicorn main:app --host 0.0.0.0 --port 8000 --workers 4

# Or use gunicorn
command: gunicorn main:app -w 4 -k uvicorn.workers.UvicornWorker
```

## Troubleshooting

### Containers won't start
```bash
docker-compose logs
docker-compose exec gateway python main.py  # Test directly
```

### JWT token errors
```bash
# Check JWT_SECRET is set
docker-compose exec gateway env | grep JWT_SECRET

# Regenerate if needed
docker-compose down
JWT_SECRET=$(python3 -c "import secrets; print(secrets.token_urlsafe(32))")
export JWT_SECRET
docker-compose up -d
```

### HTTPS certificate errors
```bash
# Verify cert is valid
openssl x509 -in certs/cert.pem -text -noout

# Check nginx is reading cert correctly
docker-compose exec nginx nginx -t
```

### Embedding service not responding
```bash
docker-compose logs embedding_minilm
docker-compose exec embedding_minilm curl http://localhost:8001/health
```

## Rollback Plan

```bash
# Keep tagged versions
docker-compose build --tag embedding-gateway:v1.0.0 gateway

# Quick rollback
docker tag embedding-gateway:v1.0.0 embedding-gateway:latest
docker-compose up -d gateway
```
