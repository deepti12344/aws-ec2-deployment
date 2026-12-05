#!/bin/bash
# Launch the Notes API on a new EC2 instance with the AWS CLI.
# Requires: aws configure (IAM user with EC2 permissions), default VPC.
set -euo pipefail

REGION="${REGION:-ap-south-1}"
NAME="notes-api"
INSTANCE_TYPE="${INSTANCE_TYPE:-t2.micro}"          # Free Tier eligible
MY_IP="$(curl -s https://checkip.amazonaws.com)/32"
cd "$(dirname "$0")"

echo "1/5 Finding the latest Amazon Linux 2023 AMI"
AMI_ID=$(aws ssm get-parameters --region "$REGION" \
  --names /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
  --query 'Parameters[0].Value' --output text)

echo "2/5 Creating key pair (if missing)"
if ! aws ec2 describe-key-pairs --region "$REGION" --key-names "$NAME-key" >/dev/null 2>&1; then
  aws ec2 create-key-pair --region "$REGION" --key-name "$NAME-key" \
    --query 'KeyMaterial' --output text > "$NAME-key.pem"
  chmod 400 "$NAME-key.pem"
fi

echo "3/5 Creating security group: HTTP from anywhere, SSH only from $MY_IP"
SG_ID=$(aws ec2 describe-security-groups --region "$REGION" --filters Name=group-name,Values="$NAME-sg" \
  --query 'SecurityGroups[0].GroupId' --output text)
if [ "$SG_ID" = "None" ]; then
  SG_ID=$(aws ec2 create-security-group --region "$REGION" --group-name "$NAME-sg" \
    --description "Notes API web server" --query GroupId --output text)
  aws ec2 authorize-security-group-ingress --region "$REGION" --group-id "$SG_ID" --protocol tcp --port 80 --cidr 0.0.0.0/0
  aws ec2 authorize-security-group-ingress --region "$REGION" --group-id "$SG_ID" --protocol tcp --port 22 --cidr "$MY_IP"
fi

echo "4/5 Launching instance"
INSTANCE_ID=$(aws ec2 run-instances --region "$REGION" \
  --image-id "$AMI_ID" --instance-type "$INSTANCE_TYPE" \
  --key-name "$NAME-key" --security-group-ids "$SG_ID" \
  --user-data file://user-data.sh \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$NAME}]" \
  --query 'Instances[0].InstanceId' --output text)
aws ec2 wait instance-running --region "$REGION" --instance-ids "$INSTANCE_ID"

echo "5/5 Waiting for the app to come up"
IP=$(aws ec2 describe-instances --region "$REGION" --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
for i in $(seq 1 30); do
  if curl -sf "http://$IP/api/health" >/dev/null; then break; fi
  sleep 10
done

echo
echo "Deployed: http://$IP/api/health"
echo "SSH:      ssh -i $NAME-key.pem ec2-user@$IP"
echo "Instance: $INSTANCE_ID (remember to run teardown.sh when done)"
