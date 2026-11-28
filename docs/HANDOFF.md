# Handoff

## 2026-11-28 roborev 指摘対応（年度繰越・PDFファイル名）

- `FiscalYearRolloverService` は `closing_date` 以前で最新の `[期首残高繰越 ` 伝票の `recorded_on` を始点にして `start_date..closing_date` を集計し、繰越伝票が1件もない場合は `closing_date` 以前の全期間を集計する。
- `InvoicePdfGenerator` の保存ファイル名は `<invoice_id>-<sanitized_invoice_number>.pdf` 形式で一意にしている（ダウンロード時のファイル名は従来どおり `invoice_number.pdf`）。

## 2026-11-28 会計ロジック・請求書/見積書PDFの修正

- `FiscalYearRolloverService` は `from_year` 内の伝票（`Date.new(from_year, 1, 1)..closing_date`）のみを集計する。前年度の期首残高繰越伝票が `to_year-01-01` に作成されるため、2年目以降も二重計上されない。
- `Voucher` の貸借計算は `marked_for_destruction?` な行を除外する。
- `Invoice#update_with_voucher!` は更新時に `pdf_path` を `nil` に戻すため、一覧の `PDF` リンクは次回アクセス時に最新内容で再生成する。売上伝票の `recorded_on` も請求日に同期される。
- `InvoicePdfGenerator` と `EstimatePdfService` は `INVOICE_CLI` / `INVOICE_COMMAND` のどちらも受け付ける。`InvoicePdfGenerator` の数量 `.to_i` は Go 側 `invoice/main.go` の `Quantities []int` 仕様に合わせたもの。

## 2026-11-28 請求書詳細画面の PDF 生成ボタン修正

- `app/views/invoices/show.html.erb` の `PDF生成` ボタンは `POST /invoices/:id/generate_pdf` で PDF をダウンロードするため、`form: { data: { turbo: false } }` を指定して Turbo Drive を無効化している。
- `button.pill` には `cursor: pointer` とホバー反応を付けて、ただのラベルと見分けがつくようにしている。

## 2026-10-02 Tailscale 経由のデプロイ

- デプロイ構成・Secrets・Tailscale の設定は `docs/deploy.md` を参照。
- 旧 Secrets `TAILSCALE_AUTH_KEY`, `EC2_HOST`, `EC2_PORT` は削除済み。最初に作った Tailscale auth key の revoke は未確認。

## 2026-10-01 請求書複製時の備考引き継ぎ修正

- `InvoicesController#new` は複製時に複製元の `note` をそのまま引き継ぐ。前月の備考を使うのは通常の新規作成時だけ。

## 2026-10-01 請求書一覧の操作ボタン表示調整

- 請求書一覧は `.invoice-index-table` の固定レイアウトで列幅を管理する。
- 請求先・件名は `.invoice-cell-truncate` で省略表示され、`title` 属性で全文を確認できる。
- 操作ボタン欄は `.invoice-actions` で改行を抑止する。
- 請求先の表示は `short_name` 優先で、未入力なら `client_name` を使う。省略名は請求書フォームから編集でき、複製にも引き継ぐ。

## 2026-10-01 請求書複製作成

- 請求書一覧の `複製` は `new_invoice_path(copy_from: invoice)` へ遷移する。
- 複製フォームは発行元・請求先・件名・明細JSON・備考を引き継ぐ。
- 請求番号は新規請求日を基準にモデルで自動採番され、請求日は会計年度の初期値、支払期限はその1か月後。
- 複製した請求書は通常の新規作成と同じく保存時に売上伝票を作成する。

## 2026-07-01 勘定科目ロック解除

- 年度繰越成功時に `accounts.is_lock` は全件 `false` になる。
- 既存本番データの解除は `bin/rails accounts:unlock_all` を実行する。
- `accounts:unlock_all` は対象件数を標準出力に表示するだけで、ロック済み以外の勘定科目は変更しない。

## 2026-07-01 科目別入力の金額ラベル改善

- 科目別入力の金額欄は、選択科目から見た増減額のまま。
- 正の金額は残高増、負の金額は残高減として登録される。
- 銀行科目では入金を正、出金を負で入力する。

## 2026-07-01 無効な取込ルール検出と勘定科目一覧UI調整

- CSV取込画面に、科目表に存在しない科目コードを参照する自動取込ルールが表示される。
- 表示された無効ルールはCSV取込画面のボタンで一括削除できる。
- 取込時の自動マッチは有効かつ未ロックの科目コードを持つルールだけを使う。
- 勘定科目一覧の行アクションボタンは `account-row-action` で高さ・最小幅を揃えている。

## 2026-07-01 科目別入力の期間フィルタ

- 科目別入力は `from_month` / `to_month` クエリで月単位に絞り込める。
- 月指定は現在の会計年度内だけ有効。
- 画面上は `1月` から `12月` の月選択として表示される。
- 月選択は `86px` 幅で固定している。
- 貸借残高は表示期間内の累計ではなく、年度内の通し残高を表示する。
- 科目別入力から詳細編集へ渡す戻り先には、摘要・表示期間・アンカーが含まれる。

## 2026-07-30 請求書備考欄の入力改善

- 請求書の `note` はPDFの備考欄へ出力される既存カラムを使う。
- 新規請求書では、請求日の前月にある最新請求書の `note` を初期値にする。
- 備考欄は請求情報セクション内に表示され、振込先などを入力する想定。

## 2026-09-17 見積書複製作成と数値表示改善

- 見積書一覧の `複製` は `new_estimate_path(copy_from: estimate)` へ遷移する。
- 複製フォームでは発行元・見積先・税率・備考・明細を引き継ぐ。
- 見積番号・発行日・有効期限は `EstimatesController#new_estimate_defaults` の値を使う。
- 見積フォームの税率と単価は整数表示にしている。保存値は既存の decimal カラムのまま。

## 2026-09-17 Ruby dependency security update

- `scan_ruby` の bundler-audit 失敗は依存 gem の advisory 更新が原因。
- `Gemfile.lock` は Rails `8.1.3.1` と関連する修正版 gem に更新済み。
- ローカルでは最新 ruby-advisory-db で `bin/bundler-audit` が成功している。

## 2026-09-30 json gem の固定

- `json` 3.x は Rails 8.1.3.1 の `ActiveSupport::JSON.decode` と非互換で、cookie セッション読込時に 500 になる。
- `Gemfile` で `json` を `~> 2.19` に固定している。Rails 側が対応したら外してよい。
- 本番反映には `bundle install` とアプリの再起動が必要。
