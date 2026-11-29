# Work Log

## 2026-11-29

- CI が 11/28 の push から全滅していた原因と対応：
  - `ubuntu-latest` が 26.04 になり、setup-ruby に Ruby 3.4.8 のビルドがない → `.ruby-version`・`mise.toml`・`Dockerfile` を 3.4.13 に（本番はすでに 3.4.13 で動いていた。サーバーの `mise.toml` の手書きの変更は戻した）。
  - bundler-audit が Rails 8.1.3.1 ほかの脆弱性で止まる → `bundle update --conservative` で Rails 8.1.4.1、rack、nokogiri、puma、net-ssh、sqlite3 などを上げた。
  - deploy の SSH がタイムアウト → 11/3 ごろ tailnet で Tailnet Lock を有効にしたため、OAuth client の runner は通信できない。liberation・dedications と同じく、署名済み認証キー（`TAILSCALE_AUTHKEY`）と `tailscale/github-action` v4.4.0 に切り替え。`TS_OAUTH_CLIENT_ID` / `TS_OAUTH_SECRET` は不要になった。

## 2026-11-28

- roborev Job `#4` の指摘に対応：
  - `FiscalYearRolloverService#grouped_balances` の集計始点を `closing_date` 以前で最新の `[期首残高繰越 ` 伝票の日付（`latest_opening_voucher_date`）に変更し、年度を飛ばした繰越でも二重計上されないよう修正。
  - 年度飛ばし繰越の回帰テストを追加し、`bin/rails test`（34 runs, 0 failures）と `bin/rubocop`（2 files, 0 offenses）が成功。

## 2026-11-28

- roborev Job `#2` の指摘に対応：
  - `FiscalYearRolloverService#grouped_balances` で前年度繰越伝票（`[期首残高繰越 #{from_year-1}->#{from_year}]`）の有無を確認し、あるときだけ `from_year-01-01..closing_date`、ないときは `closing_date` 以前の全期間を集計するよう修正。
  - `InvoicePdfGenerator#safe_file_stem` に `@invoice.id` を含めて保存ファイル名を一意化。
  - 回帰テストを追加し、`bin/rails test`（33 runs, 0 failures）と `bin/rubocop`（4 files, 0 offenses）が成功。

## 2026-11-28

- `FiscalYearRolloverService#grouped_balances` の集計期間を `Date.new(from_year, 1, 1)..closing_date` に限定し、2年連続繰越で残高が二重計上されないよう修正。
- `Voucher#total_debit` / `total_credit` / `balanced_entries` から `marked_for_destruction?` な行を除外し、`blank_line?` に `:account_code` を追加。
- `Invoice#update_with_voucher!` で `pdf_path` をリセットし、`Invoice#ensure_voucher!` で既存伝票の `recorded_on` を `invoice_date` に同期するよう修正。
- `InvoicePdfGenerator` と `EstimatePdfService` で `INVOICE_CLI` / `INVOICE_COMMAND` の両方を参照するよう統一し、`InvoicePdfGenerator` に `Errno::ENOENT` 捕捉とファイル名サニタイズを追加。
- 請求書・見積書のダウンロード系 `link_to` に `data: { turbo: false }` を追加。
- 各種回帰テストを追加し、`bin/rails test`（32 runs, 0 failures）と `bin/rubocop`（10 files, 0 offenses）が成功。

## 2026-11-28

- 請求書詳細画面（`app/views/invoices/show.html.erb`）の `PDF生成` ボタンで、Turbo Drive が POST フォーム送信をインターセプトして PDF ダウンロードが動作しない問題を修正（`form: { data: { turbo: false } }` を追加）。
- `app/assets/stylesheets/application.css` の `button.pill` に `cursor: pointer`、`a.pill:hover, button.pill:hover` にホバー反応を追加。
- `test/controllers/invoices_controller_test.rb` に請求書詳細画面の `PDF生成` ボタン出力テストを追加し、`bin/rails test test/controllers/invoices_controller_test.rb` が成功。

## 2026-10-02

- `deploy` ジョブを `appleboy/ssh-action` による公開 SSH から、Tailscale 経由の SSH に変更。
- 使い切りの auth key で 2 回目の実行が失敗したため、`tailscale/github-action@v3` と OAuth client（`tag:ci`）に切り替えた。
- アプリは EC2 本体ではなく nspawn コンテナにあるため、接続先を `65522` 番にし、CI 専用鍵 `EC2_SSH_KEY` を作り直した。
- run `36971777823` で全ジョブ成功。コンテナの `~/summa` が `9ff1992` に更新されたことを確認。

## 2026-10-01

- 請求書複製時に `default_invoice_note` が複製元の備考を上書きしていたため、新規作成時だけ前月備考を初期値にするよう修正。
- 複製時は備考が空文字の場合も含め、複製元の値を維持する。
- `git diff --check` が成功。テストは未実行。

## 2026-10-01

- 請求書一覧テーブルの列幅を固定し、請求先・件名を省略記号付きの1行表示に変更。
- 複製・編集・PDFの操作欄を改行禁止にし、ボタンの左右余白を詰めた。
- `invoices.short_name` と請求書フォームの省略名入力を追加し、一覧では省略名があれば優先表示する。
- `git diff --check` が成功。テストとマイグレーション実行は未完了（ローカルに `json-2.21.2` がなく Rails を起動できないため）。

## 2026-10-01

- 請求書一覧に `複製` ボタンを追加。
- `GET /invoices/new?copy_from=ID` で発行元・請求先・件名・明細・備考を引き継いだ新規フォームを表示するよう変更。
- 複製時の請求番号はモデルの自動採番を使い、請求日・支払期限は新規作成時の初期値に差し替える。
- `git diff --check` が成功。テストは未実行。

## 2026-07-01

- `FiscalYearRolloverService#execute!` で繰越伝票保存後に全勘定科目の `is_lock` を解除するよう変更。
- `accounts:unlock_all` Rake task を追加。
- `FiscalYearRolloverServiceTest` を追加し、ロック済み科目を含む繰越後に全ロックが解除されることを確認。
- `bin/rails test test/services/fiscal_year_rollover_service_test.rb` と `bin/rails test` が成功。

## 2026-07-01

- 科目別入力の金額ラベルを `費用` から `入出金額` に変更。
- 入出金額ヘッダへ、正の金額は残高増・負の金額は残高減であることを示す tooltip を追加。
- `bin/rails test` が成功。

## 2026-07-01

- CSV取込画面に、科目表に存在しない科目コードを持つ取込ルールの検出表示を追加。
- 無効な取込ルールを一括削除する `DELETE /bank_imports/invalid_import_rules` を追加。
- `ImportRule.match_for` が存在しない科目・ロック中科目のルールを使わないよう変更。
- 勘定科目一覧の `科目` / `明細` / `保存` / `削除` ボタンサイズを `account-row-action` で統一。
- `bin/rails test` が成功。

## 2026-07-01

- 科目別入力に `from_month` / `to_month` の月単位フィルタを追加。
- 科目別入力から詳細へ遷移した後、更新・削除時に表示期間条件を保持して戻るよう変更。
- `VouchersControllerTest` に期間フィルタと削除後リダイレクトのテストを追加。
- `bin/rails test test/controllers/vouchers_controller_test.rb` と `bin/rails test` が成功。

## 2026-07-01

- 科目別入力の表示期間UIを `YYYY-MM` 入力から月選択へ変更。
- 表示期間で絞り込んでも貸借残高が年度内の通し残高になるように変更。
- 追加行の次回残高も年度内の現在残高を基準にするよう調整。
- `bin/rails test test/controllers/vouchers_controller_test.rb` と `bin/rails test` が成功。

## 2026-07-01

- 科目別入力の表示期間月選択を `86px` 幅に調整し、フィルタ行が1行に収まりやすくした。
- `bin/rails test` が成功。

## 2026-07-30

- 請求書フォームの備考欄を品目セクション下部から請求情報セクションへ移動。
- 備考欄に振込先・支払条件向けの placeholder を追加。
- 新規請求書作成時に前月請求書の備考を引き継ぐ `default_invoice_note` を追加。
- `bin/rails test test/controllers/invoices_controller_test.rb` と `bin/rails test` が成功。

## 2026-09-17

- 見積書一覧に `複製` ボタンを追加。
- `GET /estimates/new?copy_from=ID` で既存見積の発行元・見積先・税率・備考・明細を引き継いだ新規作成フォームを表示するよう変更。
- 複製時の見積番号・発行日・有効期限は新規作成時の初期値に差し替えるようにした。
- 見積フォームの税率・単価を整数表示にし、`10.0` や `50000.0` が出ないようにした。
- `bin/rails test test/controllers/estimates_controller_test.rb` と `bin/rails test` が成功。

## 2026-09-17

- GitHub Actions の `scan_ruby` で `bin/bundler-audit` が依存 gem の脆弱性を検出して失敗していた。
- `Gemfile.lock` を更新し、Rails を `8.1.3.1`、`json` を `3.0.2`、`loofah` を `2.25.2`、`mail` を `2.9.1`、`rails-html-sanitizer` を `1.7.1`、`sqlite3` を `2.9.6` へ更新。
- `bin/bundler-audit update` 後の `bin/bundler-audit`、`bin/brakeman --no-pager`、`bin/rails test`、`bin/rubocop -f github` が成功。

## 2026-09-30

- 本番で `/` が `ActionView::Template::Error (wrong number of arguments (given 2, expected 1))` で 500 になっていた。
- 原因は `json 3.0.2` の `JSON.parse` が positional options hash を受けなくなり、ActiveSupport 8.1.3.1 の `JSON.parse(json, options)` が失敗すること。セッション cookie を読む `flash[:notice]` で発生する。
- `Gemfile` で `json` を `~> 2.19` に固定し、`json 2.21.2` に更新。
- flash 付きリダイレクト後に `/` を表示する controller test を追加。`bin/rails test`、`bin/rubocop`、`bin/bundler-audit` が成功。
