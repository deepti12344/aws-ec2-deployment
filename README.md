# AWS EC2 Deployment: from launch to live in the cloud

**Year:** 2024 · **Type:** Academic project · **Stack:** AWS EC2, AWS CLI, Amazon Linux 2023, Nginx, systemd, Python

This project takes a small Python web API from my laptop to a public URL on AWS. Everything is scripted: one command launches and configures the server, another removes it.

## Architecture

```
   Internet
      |
      v  port 80 (HTTP)                 port 22 (SSH, my IP only)
+--------------------------- Security Group ----------------------------+
|  EC2 instance  t2.micro, Amazon Linux 2023                            |
|                                                                       |
|   Nginx :80  --- /api/* --->  notes-api (systemd)  127.0.0.1:8000     |
|      |                              |                                 |
|      +-- / landing page             +-- SQLite  /opt/notes-api/data   |
+-----------------------------------------------------------------------+
```

## Steps automated by `infra/deploy.sh`

| Step | AWS concept |
|---|---|
| 1. Look up the latest Amazon Linux AMI | SSM public parameters, AMIs |
| 2. Create an SSH key pair | EC2 key pairs |
| 3. Create a security group: HTTP open, SSH only from my IP | Security groups (least privilege) |
| 4. Launch a t2.micro with user data | EC2 instances, Free Tier, user data |
| 5. Wait until `/api/health` responds | Instance lifecycle, health checks |

`infra/user-data.sh` runs on first boot: installs Nginx and Python, creates a non-root service user, installs the app as a **systemd** service (auto-restart on failure) and puts **Nginx** in front as a reverse proxy.

## Repository layout

```
app/app.py                 Notes API (Python standard library + SQLite)
infra/deploy.sh            Launch everything with the AWS CLI
infra/user-data.sh         First-boot server setup
infra/notes-api.service    systemd unit with basic hardening
infra/nginx.conf           Reverse proxy config
infra/teardown.sh          Delete instance, security group and key pair
```

## Usage

```bash
aws configure                    # IAM user with EC2 permissions
./infra/deploy.sh
# Deployed: http://13.233.x.x/api/health

curl -X POST http://13.233.x.x/api/notes -H "Content-Type: application/json" -d '{"text":"hello from EC2"}'
curl http://13.233.x.x/api/notes

./infra/teardown.sh              # avoid charges
```

Run the API locally without AWS:

```bash
NOTES_DB=./notes.db python3 app/app.py
```

## What I learned

- Launching and connecting to EC2 instances, and what AMIs, instance types and key pairs are
- Opening only the ports that are needed with security groups
- Automating server setup with user data instead of clicking through the console
- Running an app reliably with systemd and serving it through Nginx
- Cleaning up resources to stay inside the Free Tier
