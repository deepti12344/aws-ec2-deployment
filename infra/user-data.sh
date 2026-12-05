#!/bin/bash
# EC2 user data: runs once as root on first boot (Amazon Linux 2023).
# Installs Nginx + Python, pulls the app, runs it as a systemd service behind Nginx.
set -euxo pipefail

dnf update -y
dnf install -y nginx python3 git

# App user and code
useradd --system --create-home --home-dir /opt/notes-api notesapp || true
git clone https://github.com/deepti12344/aws-ec2-deployment.git /tmp/src
cp /tmp/src/app/app.py /opt/notes-api/app.py
mkdir -p /opt/notes-api/data
chown -R notesapp:notesapp /opt/notes-api

# systemd service
cp /tmp/src/infra/notes-api.service /etc/systemd/system/notes-api.service
systemctl daemon-reload
systemctl enable --now notes-api

# Nginx reverse proxy on port 80 -> app on 127.0.0.1:8000
cp /tmp/src/infra/nginx.conf /etc/nginx/conf.d/notes-api.conf
systemctl enable --now nginx
systemctl reload nginx
