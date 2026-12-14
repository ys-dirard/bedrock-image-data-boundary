# Track B 事実の確認（2026-12-14、AWS の公式ドキュメントから）

| 項目 | 分かったこと | 出典 |
| --- | --- | --- |
| どのリージョンで処理されたか | CloudTrail の `additionalEventData.inferenceRegion` に出る。記録は呼び出し元のリージョンの CloudTrail だけに残る | cross-region-inference.html |
| JP Geo の行き先 | Nova 2 Lite（`jp.amazon.nova-2-lite-v1:0`）: 呼び出し元は東京だけ、行き先は東京・大阪。Claude Haiku 4.5（`jp.anthropic.claude-haiku-4-5-20251001-v1:0`）: 呼び出し元・行き先とも東京・大阪 | 各モデルカード |
| Global の行き先 | すべての商用リージョン。Nova 2 Lite の Global のアジアの行き先に大阪は入っていない | inference-profiles-support.md、モデルカード |
| Qwen3 VL 235B A22B | Geo も Global もなし。東京のリージョンの中だけ（`qwen.qwen3-vl-235b-a22b`） | モデルカード |
| 料金 | Global は約 10% 安い。Geo は通常の料金。料金は呼び出し元のリージョンで決まり、行き先による追加料金はない | cross-region-inference.html |
| 保存されるデータ | Geo でも「データは元のリージョンに残る」。ただし推論中のプロンプトと出力は呼び出し元の外に出うる。不正利用の検知が必要なモデルでは、行き先のリージョンで保存されることがある。Haiku 4.5 のモデルカードには「Geo と Global は単一リージョンのデータの所在を保証しない」とある | geographic-cross-region-inference.html、Haiku 4.5 モデルカード |
| Global を禁止する | `aws:RequestedRegion` が `unspecified` かつ `bedrock:InferenceProfileArn` が `global.*` を Deny（ブログの SCP の例）。JP Geo だけに絞るなら `jp.*` 以外の推論プロファイルを Deny | Securing Bedrock CRIS（AWS ML Blog） |
| 呼び出しのログと画像 | Converse で渡した画像は、S3 への出力と画像のログを有効にしていると S3 に残る。100 KB を超える本文やバイナリは個別のオブジェクトとして S3 に置かれる。CloudWatch Logs は 100 KB まで | model-invocation-logging.md |
| 矛盾 | inference-profiles-support.md に「Global は Claude Sonnet 4 だけ」とあるが、Nova 2 Lite と Haiku 4.5 のモデルカードには Global がある。モデルカードを正とし、PC で実際に呼べるかを確かめる | ― |

まだ確かめていないこと（PC のセッション0で確かめる）

- VPC インターフェースエンドポイント（bedrock-runtime）と NAT Gateway の東京の時間単価
- 呼び出しのログの設定の項目名（画像を残す／残さないを分けられるか）
- Global の呼び出しが VPC エンドポイント経由でも通るか（行き先が外でも、呼び出し元の通信は東京の閉じた経路で済むか）

## AWS CLI で確かめたこと（2026-12-14、CloudShell 東京）

| 項目 | 結果 |
| --- | --- |
| 推論プロファイル | jp.amazon.nova-2-lite-v1:0、global.amazon.nova-2-lite-v1:0、jp/global の claude-haiku-4-5 は、どれも ACTIVE |
| JP Geo の行き先（get-inference-profile のモデル ARN のリージョン） | Nova 2 Lite・Haiku 4.5 とも ap-northeast-1 と ap-northeast-3 だけ |
| Global の行き先 | モデル ARN が `arn:aws:bedrock:::foundation-model/...`（リージョンが空＝特定のリージョンに決まらない）と東京の2つ |
| Qwen3 VL | qwen.qwen3-vl-235b-a22b は ACTIVE、ON_DEMAND |
| VPC インターフェースエンドポイント（東京） | 0.014 USD/時（1 エンドポイント・1 AZ あたり）、データ 0.01 USD/GB |
| NAT Gateway（東京） | 0.062 USD/時、データ 0.062 USD/GB |
| 呼び出しのログ | いまは設定なし（get-model-invocation-logging-configuration が空） |
| 12月の累計 | 1.85 USD（12/1〜12/14、Cost Explorer） |

置いておくだけの費用（1か月 730 時間）: VPC エンドポイント 2 AZ ≒ 20.4 USD、NAT Gateway 1つ ≒ 45.3 USD（＋通ったデータの量）。
