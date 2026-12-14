#!/bin/bash
# B4: 呼び出しのログで、画像がどこに残るか。設定を変えて各10枚流し、最後に必ず元（設定なし）に戻す
set -u; R=ap-northeast-1; A=$(aws sts get-caller-identity --query Account --output text); B=jawsdays-b-$A-apne1
aws bedrock get-model-invocation-logging-configuration --region $R > b4_before.json
cat > b4_bucket_policy.json <<P
{"Version":"2012-10-17","Statement":[{"Sid":"BedrockLogs","Effect":"Allow","Principal":{"Service":"bedrock.amazonaws.com"},"Action":"s3:PutObject",
"Resource":"arn:aws:s3:::$B/invlogs/AWSLogs/$A/BedrockModelInvocationLogs/*",
"Condition":{"StringEquals":{"aws:SourceAccount":"$A"},"ArnLike":{"aws:SourceArn":"arn:aws:bedrock:$R:$A:*"}}}]}
P
aws s3api put-bucket-policy --bucket $B --policy file://b4_bucket_policy.json
cfg(){ aws bedrock put-model-invocation-logging-configuration --region $R --logging-config "{\"s3Config\":{\"bucketName\":\"$B\",\"keyPrefix\":\"invlogs\"},\"textDataDeliveryEnabled\":true,\"imageDataDeliveryEnabled\":$1,\"embeddingDataDeliveryEnabled\":false}"; }
cfg true;  sleep 120; python3 b_run.py --config B4b_img_on  --model jp.amazon.nova-2-lite-v1:0 --csv visa_platform_100.csv --root visa --n 10 --offset 70 --out runs/b4.jsonl > /dev/null; sleep 300
cfg false; sleep 120; python3 b_run.py --config B4b_img_off --model jp.amazon.nova-2-lite-v1:0 --csv visa_platform_100.csv --root visa --n 10 --offset 80 --out runs/b4.jsonl > /dev/null; sleep 300
aws bedrock delete-model-invocation-logging-configuration --region $R
echo "after: $(aws bedrock get-model-invocation-logging-configuration --region $R)"
echo B4_CALLS_DONE
