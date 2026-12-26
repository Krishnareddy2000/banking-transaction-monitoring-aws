"""Banking transaction monitoring Lambda.
API Gateway -> Lambda -> DynamoDB + SNS alert for high-value transactions.
"""
import json, os, uuid
from datetime import datetime, timezone
from decimal import Decimal
import boto3

TABLE = os.environ.get("TABLE_NAME", "transactions")
TOPIC = os.environ.get("ALERT_TOPIC_ARN", "")
THRESHOLD = Decimal(os.environ.get("HIGH_VALUE_THRESHOLD", "10000"))
dynamodb = boto3.resource("dynamodb")
sns = boto3.client("sns")

def handler(event, context):
    try:
        body = json.loads(event.get("body") or "{}")
        account_id = body["account_id"]
        amount = Decimal(str(body["amount"]))
    except Exception:
        return {"statusCode": 400, "body": json.dumps({"error": "account_id and amount are required"})}
    txn = {
        "transaction_id": str(uuid.uuid4()),
        "account_id": account_id,
        "amount": amount,
        "currency": body.get("currency", "CAD"),
        "type": body.get("type", "transfer"),
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "flagged": amount >= THRESHOLD,
    }
    dynamodb.Table(TABLE).put_item(Item=txn)
    if txn["flagged"] and TOPIC:
        sns.publish(TopicArn=TOPIC, Subject="High-value banking transaction",
                    Message=f"Transaction {txn['transaction_id']} for {account_id}: {amount} {txn['currency']}")
    return {"statusCode": 201, "body": json.dumps({"transaction_id": txn["transaction_id"], "flagged": txn["flagged"]})}
