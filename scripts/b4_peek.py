import boto3, json, gzip, sys
B=sys.argv[1]; s3=boto3.client('s3',region_name='ap-northeast-1')
cfg={json.loads(l)['request_id']:json.loads(l)['config'] for l in open('runs/b4.jsonl') if 'request_id' in l}
seen=set()
for p in s3.get_paginator('list_objects_v2').paginate(Bucket=B,Prefix='invlogs/'):
  for o in p.get('Contents',[]):
    k=o['Key']
    if '/data/' in k or not k.endswith('.gz'): continue
    for line in gzip.decompress(s3.get_object(Bucket=B,Key=k)['Body'].read()).decode().splitlines():
      r=json.loads(line); c=cfg.get(r.get('requestId'))
      if c and c not in seen:
        seen.add(c); img=r['input']['inputBodyJson']['messages'][0]['content'][0]
        print(c, json.dumps(img)[:160])
