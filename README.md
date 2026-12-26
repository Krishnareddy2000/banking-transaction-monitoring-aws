# Banking Transaction Monitoring - AWS

A serverless banking-sector DevOps project that ingests transactions, stores them, detects high-value / suspicious activity, and alerts operations teams in near real time.

> Portfolio / learning project. Demo data only; no real customer or banking data is used.

## Architecture
Client / core-banking events -> Amazon API Gateway -> AWS Lambda (validate + enrich)
  -> Amazon DynamoDB (transactions table, on-demand)
  -> Amazon SNS (alerts topic) -> email / SMS / Slack webhook subscribers
  -> Amazon CloudWatch (logs, metrics, alarms, dashboard)
Optional reporting copy in Amazon RDS (PostgreSQL) for SQL analytics.

## AWS services used
- API Gateway (HTTP API): POST /transactions, GET /transactions/{id}, throttling + API keys
- AWS Lambda (Python 3.12): validation, fraud rules (amount threshold, velocity), alert publishing
- DynamoDB: transactions table with account_id / timestamp keys, point-in-time recovery
- SNS: high-value transaction and error alert topic
- CloudWatch: Lambda errors/duration alarms, API 5xx alarm, log retention
- IAM: least-privilege Lambda execution role
- Terraform: all infrastructure as code
- GitHub Actions: test, package Lambda, terraform plan/apply on main

## Repository structure
- lambda/handler.py - transaction ingestion and alerting logic
- Dockerfile - container image option for Lambda / local testing
- terraform/main.tf - API Gateway, Lambda, DynamoDB, SNS, CloudWatch
- terraform/variables.tf - region, alert email, thresholds
- .github/workflows/deploy.yml - CI/CD pipeline

## Alerting rules (demo)
- Amount >= 10000: publish SNS high-value alert
- Invalid payload: HTTP 400 and CloudWatch metric
- Lambda errors > 0 in 5 minutes: CloudWatch alarm to SNS

## Example request
curl -X POST https://<api-id>.execute-api.<region>.amazonaws.com/transactions -H "Content-Type: application/json" -d '{"account_id":"demo-001","amount":15000,"currency":"CAD","type":"transfer"}'

## Deploy
cd terraform
terraform init
terraform apply -var="alert_email=you@example.com"

## Security notes
- No secrets in Git; configuration via environment variables / SSM
- DynamoDB encryption at rest, PITR enabled
- API throttling and request validation at API Gateway
- Least-privilege IAM, CloudWatch audit logs

## Author
Krishna Reddy - AWS DevOps portfolio project (banking sector).
