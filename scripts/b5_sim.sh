#!/bin/bash
# B5: 「Global の推論プロファイルを使わせない」Deny を、IAM のポリシーシミュレーターで確かめる（権限は変えない）
A=$(aws sts get-caller-identity --query Account --output text)
ALLOW='{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":"bedrock:*","Resource":"*"}]}'
DENY='{"Version":"2012-10-17","Statement":[{"Sid":"DenyGlobalProfile","Effect":"Deny","Action":["bedrock:InvokeModel","bedrock:InvokeModelWithResponseStream"],"Resource":"*","Condition":{"ArnLike":{"bedrock:InferenceProfileArn":"arn:aws:bedrock:*:*:inference-profile/global.*"}}}]}'
echo "$DENY" > b5_deny_policy.json
for p in global jp; do
  PA="arn:aws:bedrock:ap-northeast-1:$A:inference-profile/$p.amazon.nova-2-lite-v1:0"
  for R in "$PA" "arn:aws:bedrock:ap-northeast-1::foundation-model/amazon.nova-2-lite-v1:0"; do
    D=$(aws iam simulate-custom-policy --policy-input-list "$ALLOW" "$DENY" --action-names bedrock:InvokeModel --resource-arns "$R" \
      --context-entries "ContextKeyName=bedrock:InferenceProfileArn,ContextKeyValues=$PA,ContextKeyType=string" \
      --query 'EvaluationResults[0].EvalDecision' --output text)
    echo "$p | ${R##*:} | $D"
  done
done | tee b5_result.txt
