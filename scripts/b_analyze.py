"""runs/prod_*.jsonl と trail.csv を、構成ごとに集計する（遅延・トークン・1,000枚あたりの費用・処理リージョン）"""
import json, glob, csv, statistics as st, collections, re
PRICE = {  # USD / 100万トークン（pricing.yaml。global の Haiku は Global 約1割引の推定【要確認】）
 'jp.amazon.nova-2-lite-v1:0': (0.396, 3.311), 'global.amazon.nova-2-lite-v1:0': (0.36, 3.01),
 'jp.anthropic.claude-haiku-4-5-20251001-v1:0': (1.10, 5.50), 'global.anthropic.claude-haiku-4-5-20251001-v1:0': (1.00, 5.00),
 'qwen.qwen3-vl-235b-a22b': (0.64, 3.22)}
trail = {r['request_id']: r for r in csv.DictReader(open('trail.csv'))}
g = collections.defaultdict(list)
for p in sorted(glob.glob('runs/prod_*.jsonl')):
    for l in open(p):
        r = json.loads(l); g[re.sub(r'_r\d$', '', r['config'])].append(r)
out = []
for c, rs in g.items():
    ok = [r for r in rs if not r.get('error')]
    ms = sorted(r['client_ms'] for r in ok); pi, po = PRICE[ok[0]['model']]
    cost = sum(r['in_tok'] * pi + r['out_tok'] * po for r in ok) / 1e6
    reg = collections.Counter((trail.get(r['request_id'], {}).get('inference_region') or 'not_found') for r in ok)
    vpce = sum(1 for r in ok if trail.get(r['request_id'], {}).get('vpce'))
    acc = sum(1 for r in ok if ('NG' in (r.get('text') or '')) == (r['truth'] == 'anomaly')) / len(ok)
    row = dict(config=c, model=ok[0]['model'], n=len(rs), errors=len(rs) - len(ok), p50_ms=round(st.median(ms)),
               p95_ms=round(ms[int(len(ms) * .95) - 1]), in_tok=round(st.mean(r['in_tok'] for r in ok), 1),
               out_tok=round(st.mean(r['out_tok'] for r in ok), 1), usd_per_1000=round(cost / len(ok) * 1000, 4),
               regions=dict(reg), via_vpce=vpce, accuracy=round(acc, 3))
    out.append(row); print(json.dumps(row, ensure_ascii=False))
json.dump(out, open('b_summary.json', 'w'), ensure_ascii=False, indent=1)
