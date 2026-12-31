# Windows dotfiles

Windows の依存パッケージを mise で管理する。設定ファイルの配置と履歴管理は移行待ち。既存の chezmoi 環境はそのまま使える。

| PC | 指定 | 読み込む環境 |
|---|---|---|
| メイン | main | common + home + lab |
| 自宅 | home | common + home |
| 研究室 | lab | common + lab |

`main` はスクリプトの引数。mise の Environment は3つだけ。KiCad、Bitwarden、Zen Browser、SyncTrayzor は全PCに含める。PostgreSQL は home、Zotero は lab に含める。

## 依存関係の確認と導入

PowerShell 7、Git、Scoop、WinGet、mise を導入済みの Windows x64 で実行する。personal bucket はこの非公開リポジトリの bucket/ を使うので GitHub の SSH 認証が必要。laztty bucket は公式リポジトリを使う。

```powershell
./bootstrap.ps1 main -DryRun
./bootstrap.ps1 main
./bootstrap.ps1 main -Update -DryRun
./bootstrap.ps1 main -Update
```

- 実行中だけ MISE_CONFIG_DIR と MISE_ENV を指定する。通常シェルの PATH や既存のグローバル mise 設定の切り替えは行わない。導入先の Scoop、WinGet、mise の実体は通常のユーザー環境と共通。
- WinGet は Tailscale、Juliaup、VC++ ランタイムを担当する。昇格や初回ログインが必要な場合がある。Julia 本体は juliaup、Rust のバージョン選択は mise、ツールチェーンの導入は rustup が担当する。
- Zen Browser と Zotero の本体更新はアプリを閉じて `./bootstrap.ps1 main -Update` で行う。PC に合わせて main、home、lab を選ぶ。特にブラウザのセキュリティ更新を滞らせないよう定期的に実行する。
- 導入・更新後に distribution/policies.json の DisableAppUpdate を有効にする。Zen は Scoop の persist に保持される。Zotero は版ごとに再設定が必要。直接 scoop update や mise bootstrap を使った場合は `./scripts/app-update-policy.ps1 -ScoopRoot "$HOME/scoop"` で再適用する。
- 旧環境で current が実ディレクトリに変わった場合は自動修復せず、プロファイルと保存先の確認が済むまで対象外とする。
- 初回 dry-run の scoop bucket add personal 表示には URL がない。実行時はスクリプトが先に URL 付きで登録する。
- 新構成に含まれない既存のアプリやデータは削除しない。既存の gh、Pi などが PATH で優先される場合がある。
- LuaSnip のオプション依存 jsregexp は Git の sh、GNU Make、Zig、Scoop 版 Neovim を用意し、プラグインのルートで `make install_jsregexp "CC=zig cc"` を実行する。プラグイン設定自体は旧環境側にある。

## 検証

`pwsh -NoProfile -File ./tests/profiles.ps1` で実際の mise の設定解決と shim 設定を確認する。パッケージ操作はテスト用の代替処理に置き換え、アプリ内更新を検出したときの除外を検証する。
