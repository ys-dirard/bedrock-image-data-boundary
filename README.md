# bedrock-image-data-boundary

Amazon Bedrock で検査画像を VLM に渡すとき、画像はどこで処理されるのか。推論プロファイル（JP Geo／Global）とネットワーク（公開のエンドポイント／VPC エンドポイント）の組み合わせで、処理されたリージョン・遅延・費用を測り、呼び出しのログに画像が残るかを確かめた検証のコードとデータです。

- 記事: 【要確認：Qiita の URL】
- 発表: JAWS DAYS 2027 の応募（トラック B）
- 実施: 2026-12-14、AWS CloudShell（東京リージョン、ap-northeast-1）

※個人の検証です。画像は公開データ VisA（CC BY 4.0）で、業務のデータは使っていません。

## 結果の要約

| 構成 | 処理したリージョン（Nova 2 Lite） | 遅延の中央値 / 95%点 | 1,000枚あたり |
| --- | --- | --- | --- |
| ① Global、公開のエンドポイント | us-west-2 226、us-east-1 66、ap-northeast-1 8（300回） | 1,168 / 1,566 ms | 0.178 USD |
| ② JP Geo、公開のエンドポイント | ap-northeast-1 300（大阪 0） | 682 / 869 ms | 0.195 USD |
| ③ JP Geo、VPC エンドポイント | ap-northeast-1 300 | 766 / 994 ms | 0.195 USD |

- 外に出る道のない VPC からも Global は呼べ、米国で処理された（VPC エンドポイントが閉じるのは通る道で、処理する場所ではない）
- 呼び出しのログで画像の記録を有効にすると、送った画像が元の JPEG のまま S3 に残る。無効にすると `{"image": {"format": "jpeg"}}` だけが残る
- IAM の Deny（`bedrock:InferenceProfileArn` が `global.*`）で Global を拒否できる（ポリシーシミュレーターで確認）

詳しくは [results/SUMMARY.md](results/SUMMARY.md) を見てください。

## 中身

| フォルダ | 中身 |
| --- | --- |
| `scripts/` | 判定の呼び出し（`b_run.py`）、CloudTrail から処理したリージョンを取る（`b_trail.py`）、集計（`b_analyze.py`）、VPC の作成と削除（`vpc_up.sh`、`vpc_down.sh`）、ログの検証（`b4_*`）、IAM の Deny（`b5_*`） |
| `data/visa_platform_100.csv` | 使った100枚の画像 ID（pcb1・capsules、良品・不良品 各25枚） |
| `results/` | 呼び出しごとの記録（`runs/*.jsonl`）、CloudTrail の inferenceRegion（`trail.csv`）、集計（`b_summary.json`） |
| `docs/facts.md` | 公式ドキュメントと AWS CLI で確かめた事実 |

※アカウント ID は `111122223333` に置き換え、CloudTrail の送信元 IP は削っています。作ったリソースとログの設定は検証のあとに削除済みです。

## 費用

約0.45 USD の見込み（モデルの呼び出し約0.4 USD、VPC エンドポイント約1.3時間）。

## ライセンス

- コード：MIT（[LICENSE](LICENSE)）
- 画像 ID が指す画像：VisA（Amazon、CC BY 4.0）<https://github.com/amazon-science/spot-diff>
