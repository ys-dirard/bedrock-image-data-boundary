# Track B 本番の結果（2026-12-14、CloudShell 東京）

画像: VisA（AWS の Open Data、CC BY 4.0）visa_platform_100.csv の 100 枚（pcb1・capsules、良品・不良品 各 25 枚）
プロンプト: OK/NG を JSON で答えさせる（src/b_run.py）。maxTokens 30、temperature 0
処理リージョン: CloudTrail（イベント履歴）の `additionalEventData.inferenceRegion`。VPC エンドポイント経由かは `vpcEndpointId` の有無（src/b_trail.py）

## B1・B2：構成ごとの処理リージョン・遅延・費用

| 構成 | モデル（推論プロファイル） | 呼び出し元 | 件数 | 処理したリージョン | 遅延 p50 / p95（ms） | 入力 / 出力トークン | 1,000 枚あたり（USD） |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ① | Nova 2 Lite（global） | パブリック | 300 | **us-west-2 226、us-east-1 66、東京 8** | 1,168 / 1,566 | 314 / 21.6 | 0.178 |
| ② | Nova 2 Lite（jp） | パブリック | 300 | 東京 300（大阪 0） | 682 / 869 | 314 / 21.3 | 0.195 |
| ③ | Nova 2 Lite（jp） | VPC 内（エンドポイント経由 300/300） | 300 | 東京 300（大阪 0） | 766 / 994 | 314 / 21.3 | 0.195 |
| ①' | Claude Haiku 4.5（global） | パブリック | 50 | 東京 50 | 654 / 744 | 1,588 / 30 | 1.738【単価は推定】 |
| ②' | Claude Haiku 4.5（jp） | パブリック | 50 | 東京 50 | 674 / 738 | 1,588 / 30 | 1.912 |
| ③' | Qwen3 VL 235B（リージョンの中だけ） | VPC 内（エンドポイント経由 20/20） | 20 | 記録なし（リージョン間の推論ではないため、inferenceRegion が付かない） | 658 / 876 | 1,504 / 7.5 | 0.987 |
| 参考 | Nova 2 Lite（global） | VPC 内（エンドポイント経由） | 2（試運転） | us-east-1 2 | 1,475〜1,513 | 314 / 13 | ― |

- エラーは全構成で 0 件
- Global の Nova 2 Lite は、300 回中 292 回（97%）が米国で処理された。同じ Global でも Claude Haiku 4.5 は 50 回とも東京だった（モデルと混み具合で行き先が変わる。少ない件数なので「Haiku は国内に留まる」とは言えない）
- JP Geo は 600 回すべて東京。大阪で処理された呼び出しは 0 件
- Global は JP Geo より 1 枚あたり約 9% 安い（Nova 2 Lite）が、遅延の中央値は約 1.7 倍（682 → 1,168 ms）
- VPC エンドポイント経由（③）は、パブリック（②）より中央値で +84 ms
- VPC エンドポイント経由でも Global は呼べ、米国で処理された（エンドポイントが閉じるのは通る道で、処理する場所ではない）
- 精度は主題ではない（Nova 2 Lite は正答率 0.51、Haiku 4.5 は 0.50。ほぼすべて「OK」と答えた）
- Haiku 4.5 の Global の単価は「Global は約 1 割安い」から推定（1.00 / 5.00 USD）。料金表で確かめる【要確認】

## B5：Global を使わせない IAM の Deny（ポリシーシミュレーター。実際の権限は変えていない）

ポリシー（src/b5_deny_policy.json）: `bedrock:InvokeModel*` を、`bedrock:InferenceProfileArn` が `arn:aws:bedrock:*:*:inference-profile/global.*` のとき Deny

| 推論プロファイル | 推論プロファイルのリソース | 基盤モデルのリソース |
| --- | --- | --- |
| global.amazon.nova-2-lite-v1:0 | explicitDeny | explicitDeny |
| jp.amazon.nova-2-lite-v1:0 | allowed | allowed |

- 注意: 公式ドキュメントでは、`bedrock:InferenceProfileArn` は基盤モデルのリソースの評価のときだけ入る。シミュレーターではどちらにも条件キーを渡したので、実際の呼び出しでは基盤モデルの評価のところで拒否される

## B4：呼び出しのログで、画像はどこに残るか

1 回目（設定の反映待ちが短く、20 回中 1 回だけ記録された）からわかったこと:

- 画像を記録する設定では、送った画像が **元の JPEG のまま**、S3 に個別のオブジェクトとして置かれた（`.../data/<id>_input_media_00.jpeg`、253 KB と 260 KB。元の画像と同じ大きさ）
- ログ本体（JSON）には、その S3 の場所が書かれる

2 回目（設定の反映を 2 分待ち、呼び出しのあと 5 分待った。各 10 枚）:

| 設定 | ログに残った呼び出し | ログ本体（JSON）の画像の欄 | 画像そのもの |
| --- | --- | --- | --- |
| 画像を記録する（imageDataDeliveryEnabled: true） | 10/10 | `{"image": {"format": "jpeg", "source": {"s3Uri": "s3://.../data/<id>_input_media_00.jpeg"}}}` | 元の JPEG のまま S3 に 10 個（262〜273 KB） |
| 画像を記録しない（false） | 10/10 | `{"image": {"format": "jpeg"}}`（形式だけ） | 残らない |

- どちらの設定でも、プロンプトの文と出力の文は残る（textDataDeliveryEnabled: true）
- 設定の既定値を見ると、videoDataDeliveryEnabled は何も指定しなくても true になっていた（動画を送る使い方では動画が残る）
- 設定を変えてから反映されるまで、1 分ほどかかった（1 回目は反映前の呼び出しが記録されなかった）
- 最後に delete-model-invocation-logging-configuration で設定を消し、元の「設定なし」に戻したことを確かめた

## 費用（本番）

| 項目 | USD |
| --- | --- |
| Nova 2 Lite 約 920 回 | 約 0.18 |
| Claude Haiku 4.5 100 回 | 約 0.18 |
| Qwen3 VL 20 回 | 約 0.02 |
| VPC エンドポイント（2 AZ、約 1.3 時間） | 約 0.04 |
| **合計** | **約 0.4** |

## 後片付け

- CloudShell の VPC 環境 jawsdays-b: 削除済み
- VPC エンドポイント 2 つ、SG、サブネット 2 つ、VPC: 削除済み（`残り: 0 VPC, 0 endpoints`）
- S3 バケット jawsdays-b-111122223333-apne1: 中身ごと削除済み
- Bedrock の呼び出しのログの設定: 削除済み（元の「設定なし」）
