#!/bin/bash
set -euxo pipefail

# Update packages and install Python, Nginx, rsyslog, and CloudWatch Agent
dnf update -y
dnf install -y python3 python3-pip nginx rsyslog amazon-cloudwatch-agent
dnf install -y stress-ng || true

# Create application and log directories
mkdir -p /opt/cloudnova/app /var/log/cloudnova
chown -R ec2-user:ec2-user /opt/cloudnova /var/log/cloudnova
chmod 755 /var/log/cloudnova

# Write Flask application files from Terraform-encoded payloads
echo "${app_py_b64}" | base64 -d > /opt/cloudnova/app/app.py
echo "${requirements_b64}" | base64 -d > /opt/cloudnova/app/requirements.txt
chown -R ec2-user:ec2-user /opt/cloudnova/app

# Set up Python virtual environment and install dependencies
python3 -m venv /opt/cloudnova/venv
/opt/cloudnova/venv/bin/pip install --upgrade pip
/opt/cloudnova/venv/bin/pip install -r /opt/cloudnova/app/requirements.txt
chown -R ec2-user:ec2-user /opt/cloudnova/venv

# Configure systemd service for Gunicorn + Flask
cat <<'EOF' > /etc/systemd/system/cloudnova.service
[Unit]
Description=CloudNova Flask Observability Sample Application
After=network.target

[Service]
User=ec2-user
Group=ec2-user
WorkingDirectory=/opt/cloudnova/app
Environment="APP_LOG_FILE=/var/log/cloudnova/app.log"
Environment="SERVICE_NAME=cloudnova-flask-app"
ExecStart=/opt/cloudnova/venv/bin/gunicorn --workers 2 --bind 127.0.0.1:5000 app:app
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

# Configure Nginx as reverse proxy on port 80
cat <<'EOF' > /etc/nginx/nginx.conf
user nginx;
worker_processes auto;
error_log /var/log/nginx/error.log notice;
pid /run/nginx.pid;

events {
    worker_connections 1024;
}

http {
    include       /etc/nginx/mime.types;
    default_type  application/octet-stream;
    sendfile      on;
    keepalive_timeout 65;

    server {
        listen 80 default_server;
        server_name _;

        location / {
            proxy_pass http://127.0.0.1:5000;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
        }
    }
}
EOF

# Write CloudWatch Agent configuration
mkdir -p /opt/aws/amazon-cloudwatch-agent/etc
echo "${cw_agent_b64}" | base64 -d > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json

# Enable and start services
systemctl daemon-reload
systemctl enable --now rsyslog
systemctl enable --now cloudnova
systemctl enable --now nginx

# Start CloudWatch Agent with the JSON configuration
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config \
  -m ec2 \
  -s \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json
