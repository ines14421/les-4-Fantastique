#!/usr/bin/env bash
# Crée les ressources AWS du contrat dans Floci. IDEMPOTENT : peut être relancé sans erreur.
# Exécuté par le service `init` (image amazon/aws-cli) avec AWS_ENDPOINT_URL=http://floci:4566.
set -euo pipefail

BUCKET_NAME="${BUCKET_NAME:-uploads}"
QUEUE_NAME="${QUEUE_NAME:-jobs}"
DLQ_NAME="${QUEUE_NAME}-dlq"
TABLE_NAME="${TABLE_NAME:-results}"

# En mode Swarm, les identifiants arrivent par Docker secrets (comme pour l'API et le worker)
[ -f /run/secrets/aws_access_key_id ] && AWS_ACCESS_KEY_ID="$(cat /run/secrets/aws_access_key_id)"
[ -f /run/secrets/aws_secret_access_key ] && AWS_SECRET_ACCESS_KEY="$(cat /run/secrets/aws_secret_access_key)"
export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_PAGER=""

echo "==> Attente de Floci sur ${AWS_ENDPOINT_URL}"
for _ in $(seq 1 30); do
  aws s3api list-buckets >/dev/null 2>&1 && break
  sleep 2
done

# 1. Créer le bucket S3 s'il n'existe pas (head-bucket || create-bucket)
if ! aws s3api head-bucket --bucket "${BUCKET_NAME}" >/dev/null 2>&1; then
  echo "==> Création du bucket S3 : ${BUCKET_NAME}"
  aws s3api create-bucket --bucket "${BUCKET_NAME}" >/dev/null
fi

# 2. Créer la DLQ, récupérer son ARN, puis créer la queue principale avec RedrivePolicy
echo "==> Configuration de la DLQ : ${DLQ_NAME}"
DLQ_URL="$(aws sqs create-queue --queue-name "${DLQ_NAME}" --query 'QueueUrl' --output text)"
DLQ_ARN="$(aws sqs get-queue-attributes \
  --queue-url "${DLQ_URL}" \
  --attribute-names QueueArn \
  --query 'Attributes.QueueArn' \
  --output text)"

echo "==> Configuration de la queue principale : ${QUEUE_NAME}"
QUEUE_URL="$(aws sqs create-queue --queue-name "${QUEUE_NAME}" --query 'QueueUrl' --output text)"
ATTRS_JSON=$(printf '{"RedrivePolicy":"{\\"deadLetterTargetArn\\":\\"%s\\",\\"maxReceiveCount\\":\\"3\\"}"}' "${DLQ_ARN}")
aws sqs set-queue-attributes \
  --queue-url "${QUEUE_URL}" \
  --attributes "${ATTRS_JSON}"

# 3. Créer la table DynamoDB (clé de partition job_id de type S, PAY_PER_REQUEST) si absente
if ! aws dynamodb describe-table --table-name "${TABLE_NAME}" >/dev/null 2>&1; then
  echo "==> Création de la table DynamoDB : ${TABLE_NAME}"
  aws dynamodb create-table \
    --table-name "${TABLE_NAME}" \
    --attribute-definitions AttributeName=job_id,AttributeType=S \
    --key-schema AttributeName=job_id,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST >/dev/null
fi
aws dynamodb wait table-exists --table-name "${TABLE_NAME}"

echo "==> Init terminée"
