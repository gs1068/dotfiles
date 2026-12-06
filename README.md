# dotfiles

shell script ベースのシンプルな dotfiles 管理。`install.sh` を実行するだけでセットアップが完了します。

## セットアップ

### macOS / Linux

```bash
git clone git@github.com:gs1068/dotfiles.git ~/repositories/dotfiles
cd ~/repositories/dotfiles
./install.sh
```

`install.sh` は以下を行います:

1. **依存パッケージのインストール** (`scripts/deps.sh`) — Homebrew, Brewfile, oh-my-bash
2. **シンボリックリンクの作成** (`scripts/link.sh`):
   - `home/` 内のドットファイルを `~/` にリンク
   - `.claude/skills/` を `~/.claude/` にリンク
   - `.claude/settings.json` を `~/.claude/settings.json` にマージ（`scripts/claude-settings.sh`、下記参照）
   - `.codex/skills` を `~/.codex/` にリンク（Codex インストール済みの場合）
   - `.config/` 内の各ディレクトリを `~/.config/` にリンク
   - 既存ファイルがあればタイムスタンプ付きでバックアップ、既に正しいリンクならスキップ（べき等）
3. **zsh-abbr の登録** (`scripts/setup-abbr.zsh`) — zsh 利用可能な場合のみ

### Claude Code の settings.json

`~/.claude/settings.json` は Claude Code や Orca などのツールが書き換えるため、symlink ではなく実ファイルとして置きます。
dotfiles の `.claude/settings.json` には、どのマシンでも使う共通設定だけを書きます。

```bash
scripts/claude-settings.sh apply  # 共通設定を ~/.claude/settings.json にマージ
scripts/claude-settings.sh diff   # 共通設定との差分と、ローカルにしかないキーを表示
```

- 値が衝突したら dotfiles 側を優先し、配列（`permissions.allow`、`hooks` など）は和集合をとる
- dotfiles 側にないキー（ツールが追加した設定や、会社固有の `autoMode` など）はローカルに残る
- dotfiles から消したキーはローカルからは消えないので、必要なら手で消す
- ローカルで変えた設定を他のマシンにも配りたいときは、`diff` で確認して dotfiles 側に書き写す

### 外部スキル

外部リポジトリのスキルは本体を commit しません。`.agents/external-skills.json` に upstream と固定する版（`ref` のタグと、その commit の `sha`）だけを記録し、本体は `.agents/skills/` に取得します（Claude Code と Codex の両方から使うため）。

```bash
scripts/sync-external-skills.sh  # 記録した版を取得（install.sh からも実行される。jq が必要）
```

- 版の更新は Renovate（`.github/renovate.json`）が行う。upstream に新しいタグが出ると `ref` と `sha` を書き換える PR を作り、自動でマージする
- 更新を pull したら、各マシンで `scripts/sync-external-skills.sh` を実行する
- 新しく追加するときは `external-skills.json` に `name`・`repo`・`path`（upstream 内の SKILL.md があるディレクトリ）・`ref`・`sha` を書き、`.gitignore` に `.agents/skills/<name>/` を足す。`sha` は `gh api repos/<repo>/commits/<ref> --jq .sha` で調べる

### Muse

`.agents/skills/` のスキルを Muse（パーソナルエージェント）にも反映できます。Muse 固有の `skill.yaml` は `.muse/skills/` に分けて置き、Muse のクラウド側で `scripts/sync-muse-skills.sh` を実行して同期します。詳細は [.muse/README.md](.muse/README.md)。

### Windows

Git Bash (MINGW/MSYS) で `./install.sh` を実行してください。
Windows 固有の設定（`core.autocrlf`, `ghq.root`）は自動で適用されます。

PowerShell の詳細は [Windows セットアップガイド](.config/powershell/README.md) を参照してください。

## Powerlevel10k フォント

初回セットアップ時にフォントのインストールが必要です。

https://github.com/romkatv/powerlevel10k#manual-font-installation

再設定する場合:

```zsh
p10k configure
```
