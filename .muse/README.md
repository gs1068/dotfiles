# Muse

dotfiles のスキルを Muse（パーソナルエージェント）に反映するための置き場。

## 考え方

- スキルの正本は `.agents/skills/<name>/`。Claude Code・Codex・Muse で共有し、特定のツールに依存することは書かない
- Muse だけが必要とする `skill.yaml` は `.muse/skills/<name>/skill.yaml` に置く
- Muse に同期されるのは、`skill.yaml` を用意したスキルだけ

## スキルを Muse に出す

1. `.agents/skills/<name>/SKILL.md` を書く
2. `.muse/skills/<name>/skill.yaml` を書く
3. push する
4. Muse のクラウド側で同期する

```bash
# Muse のクラウド側で実行する（初回だけ dotfiles を clone しておく）
scripts/sync-muse-skills.sh            # pull して同期
scripts/sync-muse-skills.sh --dry-run  # 変更内容だけ表示（pull も変更もしない）
scripts/sync-muse-skills.sh --no-pull  # pull せず、手元の内容で同期
scripts/sync-muse-skills.sh --overwrite  # Muse 側で作った同名のスキルを dotfiles の内容で置き換える
```

モバイル版 Muse からは、チャットで同期を頼めばクラウド側でこのスクリプトが実行される。
PC では実行しない（`install.sh` からも呼ばない）。PC の Claude Code / Codex には `scripts/link.sh` が反映する。

## 同期の動き

- `rsync` が必要
- 同期先は `~/workspace/custom-skills/<name>/`（`MUSE_SKILLS_DIR` で変更できる）
- 最初に全スキルを検査し、1 つでも問題があれば何も変更せずに止まる。検査するのは次の 3 点
  - `SKILL.md` があること
  - `SKILL.md` と `skill.yaml` の `name` がディレクトリ名と一致すること
  - 同期先に、dotfiles から同期したものではない同名のスキルがないこと
- 正本の内容に `skill.yaml` を重ねて置き、同期先にだけあるファイルは消す
- 同期したスキル名を同期先の `.dotfiles-synced` に記録する。dotfiles から消したスキルは、次の同期で同期先からも消える
- 記録にないスキル（Muse 側で作ったもの）には触らない
- 外部スキル（`.agents/external-skills.json`）を出す場合は、必要なときに `scripts/sync-external-skills.sh` が呼ばれる（`jq` が必要）

## 入れてはいけないもの

このリポジトリは public。スキルには手順だけを書き、次は入れない。

- 金額、領収書、売上・経費の数字
- メールアドレス、氏名、住所などの個人情報
- 秘密ファイル（`.env`、`*.key`、`*.pem`、`credentials*` など）
