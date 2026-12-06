#!/bin/bash
# 外部スキルを取得する
#
# 外部スキルの本体は git 管理しない。.agents/external-skills.json に upstream と
# 固定する版（ref と、その commit SHA）だけを記録し、本体はこのスクリプトで
# .agents/skills/<name> に取得する。取得済みの版と同じなら何もしない。
# 版の更新は Renovate（.github/renovate.json）が行う。jq が必要。
set -euo pipefail

DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"
MANIFEST="$DOTFILES_DIR/.agents/external-skills.json"
SKILLS_DIR="$DOTFILES_DIR/.agents/skills"
MARKER=".external-sha" # 取得済みの SHA を各スキルのディレクトリに記録するファイル

field() {
  jq -r ".[$1].$2 // \"\"" "$MANIFEST"
}

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

count="$(jq length "$MANIFEST")"
for i in $(seq 0 $((count - 1))); do
  name="$(field "$i" name)"
  repo="$(field "$i" repo)"
  path="$(field "$i" path)"
  ref="$(field "$i" ref)"
  sha="$(field "$i" sha)"
  dest="$SKILLS_DIR/$name"

  if [ -z "$sha" ]; then
    echo "error: $name の sha が未記録です" >&2
    exit 1
  fi
  if ! git -C "$DOTFILES_DIR" check-ignore -q "$dest"; then
    echo "warning: .agents/skills/$name/ が .gitignore に入っていません" >&2
  fi
  if [ "$(cat "$dest/$MARKER" 2>/dev/null)" = "$sha" ]; then
    echo "skip: $name ($ref)"
    continue
  fi

  src="$work/$name"
  mkdir -p "$src"
  curl -fsSL "https://github.com/$repo/archive/$sha.tar.gz" | tar -xz -C "$src" --strip-components=1
  if [ ! -f "$src/$path/SKILL.md" ]; then
    echo "error: $repo@$ref に $path/SKILL.md がありません" >&2
    exit 1
  fi

  rm -rf "${SKILLS_DIR:?}/$name"
  cp -R "$src/$path" "$dest"
  echo "$sha" > "$dest/$MARKER"
  echo "install: $name ($ref)"
done
