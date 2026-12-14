#!/bin/bash
# 構成③の本番（VPC 環境）: Nova 2 Lite 100枚×3回、Qwen3 VL 20枚。結果は S3 へ
cd ~/b; C=visa_platform_100.csv; B=s3://jawsdays-b-111122223333-apne1/runs/
run(){ python3 b_run.py --config $1 --model $2 --csv $C --root visa --n $3 --out runs/prod_$1.jsonl > /dev/null 2>&1; aws s3 cp --quiet runs/prod_$1.jsonl $B; echo "$1 $(wc -l < runs/prod_$1.jsonl)"; }
for r in 1 2 3; do run C3_jp_vpce_r$r jp.amazon.nova-2-lite-v1:0 100; done
run C3q_qwen_vpce qwen.qwen3-vl-235b-a22b 20
echo VPC_ALL_DONE
