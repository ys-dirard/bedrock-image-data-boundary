"""CloudTrail（イベント履歴）から Converse の記録を探し、request_id で runs/*.jsonl と結ぶ。
  python3 b_trail.py runs/*.jsonl  → trail.csv と、構成 × 処理リージョンの件数を表示
"""
import sys, json, glob, csv, datetime, collections, boto3
recs = {}
for p in sys.argv[1:]:
    for l in open(p):
        r = json.loads(l)
        if r.get('request_id'): recs[r['request_id']] = r
ct = boto3.client('cloudtrail', region_name='ap-northeast-1')
start = min(datetime.datetime.fromisoformat(r['ts']) for r in recs.values()) - datetime.timedelta(minutes=5)
found = {}
for name in ('Converse', 'InvokeModel'):
    for page in ct.get_paginator('lookup_events').paginate(
            LookupAttributes=[{'AttributeKey': 'EventName', 'AttributeValue': name}], StartTime=start):
        for e in page['Events']:
            ev = json.loads(e['CloudTrailEvent'])
            rid = ev.get('requestID')
            if rid in recs:
                found[rid] = dict(event=ev.get('eventName'), aws_region=ev.get('awsRegion'),
                                  inference_region=(ev.get('additionalEventData') or {}).get('inferenceRegion'),
                                  vpce=ev.get('vpcEndpointId'), source_ip=ev.get('sourceIPAddress'),
                                  model=(ev.get('requestParameters') or {}).get('modelId'))
with open('trail.csv', 'w', newline='') as f:
    w = csv.writer(f); w.writerow(['config', 'image_id', 'request_id', 'event', 'aws_region', 'inference_region', 'vpce', 'source_ip'])
    for rid, r in recs.items():
        t = found.get(rid, {})
        w.writerow([r['config'], r['image_id'], rid, t.get('event'), t.get('aws_region'), t.get('inference_region'), t.get('vpce'), t.get('source_ip')])
cnt = collections.Counter((r['config'], found.get(rid, {}).get('inference_region', 'NOT_FOUND'), bool(found.get(rid, {}).get('vpce'))) for rid, r in recs.items())
print(f'records {len(recs)}, found in CloudTrail {len(found)}')
for k, v in sorted(cnt.items()): print(k, v)
