# デプロイ構成

`main` への push で CI の全ジョブが成功すると、`.github/workflows/ci.yml` の `deploy` ジョブが本番へデプロイする。
本番サーバーの SSH ポートはインターネットに公開しない。GitHub Actions の runner は Tailscale の tailnet に一時参加して接続する。

## 接続経路

1. `tailscale/github-action`（v4、commit SHA で固定）が、Tailnet Lock で署名済みの認証キーで runner を tailnet に参加させる。キーに設定した `tag:ci` が付き、ジョブ終了後に自動で消える。接続先への ping が通ってからデプロイを始める。
2. runner は CI 専用鍵で `admin@showway-t4g.tailb46b1.ts.net` の `65522` 番へ SSH する。このポートはアプリが動く nspawn コンテナの sshd に届く。
3. コンテナ内の `/home/admin/summa` で `scripts/deploy.sh` を実行する。

EC2 ホスト本体の `22` 番は Tailscale SSH が受けるが、CI はこれを使わない。

## GitHub Secrets

| 名前 | 内容 |
| --- | --- |
| `TAILSCALE_AUTHKEY` | `tag:ci` 付き、再利用可能・一時端末用の認証キーを Tailnet Lock の署名ノードで署名したもの（liberation・dedications と同じキー） |
| `EC2_SSH_KEY` | CI 専用 SSH 秘密鍵（ed25519、コメント `summa-ci`） |

登録・更新は `gh secret set` で行う。値は後から読み出せないので、同じ名前で登録し直すと上書きになる。

```sh
# 対話で入力する（値は画面に表示されない）
gh secret set TAILSCALE_AUTHKEY -R kusanaginoturugi/summa

# 複数行の値（SSH 秘密鍵など）はファイルから入れる
gh secret set EC2_SSH_KEY -R kusanaginoturugi/summa < 秘密鍵

# 登録済みの名前を確認する
gh secret list -R kusanaginoturugi/summa
```

`--body` で値を直接渡すとシェルの履歴に残るので使わない。

## Tailscale 側の設定

- tailnet は Tailnet Lock が有効（2026-11-03 ごろから）。OAuth client で参加した runner は署名がないため他のノードと通信できない（参加は成功するが SSH がタイムアウトする）。
- 認証キーは Tailscale の Keys 画面で `Reusable`・`Ephemeral`・`tag:ci` を指定して作り、署名ノードで `tailscale lock sign` を実行する。出力された署名済みキーを `TAILSCALE_AUTHKEY` に登録する。
- Keys 画面で作ったキーは署名前の素のキー。これをそのまま登録すると、runner は参加できても `LOCKED OUT` になり ping・SSH がタイムアウトする（2026-11-29 にこれで詰まった）。必ず `tailscale lock sign` の出力（元より長い）を登録する。
- 認証キーは最長 90 日で失効する。期限前に作り直して署名し、summa・liberation・dedications の Secret をそろえて更新する。
- ubuntu-26.04 の runner では sudo が `-E` を無視するため、`tailscale/github-action` は v4 以上を使う。
- ポリシーファイルの `tagOwners` に `tag:ci` と `tag:server` を定義している。
- EC2 ホストには `tag:server` が付き、Tailscale SSH が有効（`tailscale set --ssh`）。
- `ssh` ルールは `autogroup:admin` → `tag:server`（ユーザー `admin`, `root`）を `accept`。管理者が本体へ入るためのもので、CI 用ではない。
- `acls` は全許可のままなので、`tag:ci` からコンテナの `65522` 番へ届く。`acls` を絞る場合は `tag:ci` → `tag:server:65522` を許可すること。

## 運用メモ

- CI 専用鍵の公開鍵は、コンテナの `admin` の `~/.ssh/authorized_keys` に登録してある。
- 鍵を入れ替えるときは、新しい鍵ペアを作って公開鍵をコンテナに追記し、`gh secret set EC2_SSH_KEY < 秘密鍵` で登録してから、古い公開鍵を `authorized_keys` から消す。
- runner は毎回まっさらなので、ホスト鍵は `StrictHostKeyChecking=accept-new` で受け入れている。接続先ノードの正当性は Tailscale が担保する。
- EC2 本体の Tailscale SSH を無効化するときは、`sudo tailscale set --ssh=false` を先に実行してから `ssh` ルールを消す。逆順だと本体へ入れなくなる。
- `tailscale set --ssh` を有効にすると、Tailscale 経由で入っている SSH セッションは切断される。
