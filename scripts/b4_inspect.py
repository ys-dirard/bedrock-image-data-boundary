"""B4 の集計: invlogs/ の下のオブジェクトを数え、各呼び出しのログに画像が入っているかを見る"""
import boto3, json, gzip, sys, collections
B = sys.argv[1]; s3 = boto3.client('s3', region_name='ap-northeast-1')
runs = [json.loads(l) for l in open('runs/b4.jsonl')]
cfg_of = {r['request_id']: r['config'] for r in runs if r.get('request_id')}
objs = [o for p in s3.get_paginator('list_objects_v2').paginate(Bucket=B, Prefix='invlogs/') for o in p.get('Contents', [])]
kinds = collections.Counter(); per = collections.defaultdict(lambda: dict(logged=0, image_in_log=0, image_s3_object=0))
for o in objs:
    k = o['Key']; body = s3.get_object(Bucket=B, Key=k)['Body'].read()
    if k.endswith('.gz'): body = gzip.decompress(body)
    kinds['data_object' if '/data/' in k else 'log_file'] += 1
    if '/data/' in k: continue
    for line in body.decode().splitlines():
        try: rec = json.loads(line)
        except Exception: continue
        c = cfg_of.get(rec.get('requestId'))
        if not c: continue
        per[c]['logged'] += 1
        txt = json.dumps(rec.get('input', {}))
        if '"bytes"' in txt or '"image"' in txt: per[c]['image_in_log'] += 1
        if 's3://' in txt or 'inputBodyS3Path' in txt: per[c]['image_s3_object'] += 1
print('objects:', dict(kinds), 'sizes(KB):', sorted(round(o['Size']/1024) for o in objs)[-5:])
for c, v in sorted(per.items()): print(c, v)
json.dump(dict(objects=dict(kinds), per=per), open('b4_result.json', 'w'), indent=1)
