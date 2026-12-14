#!/bin/bash
# 構成①②の本番（パブリック）: Nova 2 Lite 100枚×3回、Haiku 4.5 50枚
cd ~/jd/b; C=visa_platform_100.csv
run(){ python3 b_run.py --config $1 --model $2 --csv $C --root visa --n $3 --out runs/prod_$1.jsonl > logs/$1.log 2>&1; echo "$1 done $(wc -l < runs/prod_$1.jsonl)" >> logs/status.txt; }
mkdir -p logs; : > logs/status.txt
( for r in 1 2 3; do run C1_global_r$r global.amazon.nova-2-lite-v1:0 100; done; run C1h_global global.anthropic.claude-haiku-4-5-20251001-v1:0 50 ) &
( for r in 1 2 3; do run C2_jp_r$r jp.amazon.nova-2-lite-v1:0 100; done; run C2h_jp jp.anthropic.claude-haiku-4-5-20251001-v1:0 50 ) &
wait; echo ALL_DONE >> logs/status.txt
