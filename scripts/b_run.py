"""Track B: 同じ画像の判定を、推論プロファイルを変えて呼ぶ。1件1行の JSONL に記録する。
  python3 b_run.py --config C1 --model global.amazon.nova-2-lite-v1:0 --csv visa_platform_100.csv --root visa --n 5 --out runs/C1.jsonl
"""
import argparse, csv, json, pathlib, time, datetime, boto3
from botocore.config import Config
P = ('You are a visual inspection assistant. Decide whether the product in the image has a defect. '
     'Answer with JSON only: {"label": "OK"} or {"label": "NG"}.')
ap = argparse.ArgumentParser()
for k in ('--config', '--model', '--csv', '--root', '--out'): ap.add_argument(k, required=True)
ap.add_argument('--n', type=int, default=5); ap.add_argument('--offset', type=int, default=0)
a = ap.parse_args()
br = boto3.client('bedrock-runtime', region_name='ap-northeast-1', config=Config(retries={'max_attempts': 3}, read_timeout=120))
rows = list(csv.DictReader(open(a.csv)))[a.offset:a.offset + a.n]
pathlib.Path(a.out).parent.mkdir(parents=True, exist_ok=True)
with open(a.out, 'a') as f:
    for r in rows:
        img = (pathlib.Path(a.root) / r['path']).read_bytes()
        t0 = time.perf_counter(); err = None
        try:
            res = br.converse(modelId=a.model,
                messages=[{'role': 'user', 'content': [{'image': {'format': 'jpeg', 'source': {'bytes': img}}}, {'text': P}]}],
                inferenceConfig={'maxTokens': 30, 'temperature': 0})
        except Exception as e:
            res, err = None, f'{type(e).__name__}: {e}'
        ms = (time.perf_counter() - t0) * 1000
        rec = dict(ts=datetime.datetime.now(datetime.timezone.utc).isoformat(), config=a.config, model=a.model,
                   image_id=r['image_id'], truth=r['label'], bytes=len(img), client_ms=round(ms, 1), error=err)
        if res:
            rec.update(request_id=res['ResponseMetadata']['RequestId'], server_ms=res['metrics']['latencyMs'],
                       in_tok=res['usage']['inputTokens'], out_tok=res['usage']['outputTokens'],
                       text=res['output']['message']['content'][0].get('text', '')[:60])
        f.write(json.dumps(rec) + '\n'); f.flush()
        print(a.config, r['image_id'], rec.get('in_tok'), rec.get('out_tok'), rec['client_ms'], (rec.get('text') or err or '')[:30])
