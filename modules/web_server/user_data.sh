#!/bin/bash
# Runs once when the server first boots: install and start a web server.
dnf install -y nginx
echo "<h1>Hello from terraform-aws-lab</h1><p>Built with Terraform.</p>" > /usr/share/nginx/html/index.html
systemctl enable --now nginx
