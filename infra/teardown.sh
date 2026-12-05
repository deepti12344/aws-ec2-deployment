#!/bin/bash
# Remove everything deploy.sh created, so nothing keeps costing money.
set -euo pipefail
REGION="${REGION:-ap-south-1}"
NAME="notes-api"

IDS=$(aws ec2 describe-instances --region "$REGION" \
  --filters "Name=tag:Name,Values=$NAME" "Name=instance-state-name,Values=pending,running,stopped" \
  --query 'Reservations[].Instances[].InstanceId' --output text)
if [ -n "$IDS" ]; then
  echo "Terminating $IDS"
  aws ec2 terminate-instances --region "$REGION" --instance-ids $IDS >/dev/null
  aws ec2 wait instance-terminated --region "$REGION" --instance-ids $IDS
fi

SG_ID=$(aws ec2 describe-security-groups --region "$REGION" --filters Name=group-name,Values="$NAME-sg" \
  --query 'SecurityGroups[0].GroupId' --output text)
[ "$SG_ID" != "None" ] && aws ec2 delete-security-group --region "$REGION" --group-id "$SG_ID"
aws ec2 delete-key-pair --region "$REGION" --key-name "$NAME-key" || true
rm -f "$(dirname "$0")/$NAME-key.pem"
echo "Cleaned up."
