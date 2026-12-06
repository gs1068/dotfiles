#!/usr/bin/env bash
# dotfiles のスキルを Muse に同期する（Muse のクラウド側で実行する。PC では実行しない）
#
# スキルの正本は .agents/skills/<name>/ で、Muse 固有のものは置かない。
# Muse が必要とする skill.yaml は .muse/skills/<name>/skill.yaml に置き、同期時に重ねる。
# 同期するのは skill.yaml を用意したスキルだけ。詳細は .muse/README.md。
#
# 同期したスキル名は同期先の .dotfiles-synced に記録する。これを使って、
#   - dotfiles から消したスキルを同期先からも消す
#   - Muse 側で作った同名のスキルを黙って上書きしない
# 記録にないスキル（Muse 側で作ったもの）には触らない。
set -euo pipefail

DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"
MUSE_SKILLS_DIR="${MUSE_SKILLS_DIR:-$HOME/workspace/custom-skills}"
SRC_DIR="$DOTFILES_DIR/.agents/skills"
OVERLAY_DIR="$DOTFILES_DIR/.muse/skills"

DRY_RUN=0
NO_PULL=0
OVERWRITE=0

usage() {
  cat <<USAGE
usage: $(basename "$0") [--dry-run] [--no-pull] [--overwrite]

  --dry-run    変更内容だけ表示する（pull も変更もしない）
  --no-pull    git pull せず、手元の clone の内容で同期する
  --overwrite  Muse 側で作った同名のスキルを dotfiles の内容で置き換える

環境変数:
  DOTFILES_DIR     dotfiles の clone（既定: このスクリプトのあるリポジトリ）
  MUSE_SKILLS_DIR  同期先（既定: \$HOME/workspace/custom-skills）
USAGE
}

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1; NO_PULL=1 ;;
    --no-pull) NO_PULL=1 ;;
    --overwrite) OVERWRITE=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $arg" >&2; usage >&2; exit 2 ;;
  esac
done

log() { printf '[sync-muse-skills] %s\n' "$*"; }
die() { printf '[sync-muse-skills] error: %s\n' "$*" >&2; exit 1; }

# YAML の先頭にある `name:` の値を取り出す（引用符は外す）
yaml_name() {
  sed -n 's/^name:[[:space:]]*//p' "$1" | head -n 1 | sed -e 's/[[:space:]]*$//' -e 's/^["'\'']//' -e 's/["'\'']$//'
}

command -v rsync >/dev/null 2>&1 || die "rsync が必要です"

if [ "$NO_PULL" -eq 0 ]; then
  log "pull: $DOTFILES_DIR"
  # ローカル変更と競合したら止まる（force pull はしない）
  git -C "$DOTFILES_DIR" pull --ff-only
fi

SYNCED_LIST="$MUSE_SKILLS_DIR/.dotfiles-synced"
was_synced() {
  [ -f "$SYNCED_LIST" ] && grep -Fxq -- "$1" "$SYNCED_LIST"
}

# --- 1. 検査（1 つでも問題があれば、何も変更せずに止まる） -------------------------

names=()
errors=()
external_synced=0
for overlay in "$OVERLAY_DIR"/*/; do
  [ -f "$overlay/skill.yaml" ] || continue
  name="$(basename "$overlay")"
  src="$SRC_DIR/$name"

  # git 管理していない外部スキルは、無ければ一度だけ取得を試みる
  if [ ! -f "$src/SKILL.md" ] && [ "$external_synced" -eq 0 ] && [ "$DRY_RUN" -eq 0 ]; then
    bash "$DOTFILES_DIR/scripts/sync-external-skills.sh"
    external_synced=1
  fi

  if [ ! -f "$src/SKILL.md" ]; then
    errors+=("$name: .agents/skills/$name/SKILL.md がありません（外部スキルなら scripts/sync-external-skills.sh で取得する）")
    continue
  fi
  n="$(yaml_name "$overlay/skill.yaml")"
  [ "$n" = "$name" ] || errors+=("$name: skill.yaml の name が '$n' です（ディレクトリ名と揃える）")
  n="$(yaml_name "$src/SKILL.md")"
  [ "$n" = "$name" ] || errors+=("$name: SKILL.md の name が '$n' です（ディレクトリ名と揃える）")
  if [ -e "$MUSE_SKILLS_DIR/$name" ] && ! was_synced "$name" && [ "$OVERWRITE" -eq 0 ]; then
    errors+=("$name: 同期先に同名のスキルがあります（dotfiles から同期したものではない）。置き換えるなら --overwrite")
  fi
  names+=("$name")
done

if [ "${#errors[@]}" -gt 0 ]; then
  for e in "${errors[@]}"; do printf '[sync-muse-skills] error: %s\n' "$e" >&2; done
  die "問題が ${#errors[@]} 件あるので、何も変更していません"
fi
# 0 件のときは消す処理にも進まない（checkout の不備で全スキルを消さないため）
[ "${#names[@]}" -gt 0 ] || die "$OVERLAY_DIR に skill.yaml のあるスキルがありません"

# --- 2. 同期 --------------------------------------------------------------------

# public リポジトリに秘密は置かない前提だが、同期先に持ち込まないよう念のため除外する
RSYNC_OPTS=(
  -a --delete
  --exclude='.env' --exclude='.env.*' --exclude='*.key'
  --exclude='*.pem' --exclude='credentials*' --exclude='.DS_Store'
)
[ "$DRY_RUN" -eq 1 ] && RSYNC_OPTS+=(--dry-run --itemize-changes)

for name in "${names[@]}"; do
  dest="$MUSE_SKILLS_DIR/$name"
  if [ "$DRY_RUN" -eq 1 ] && [ ! -d "$dest" ]; then
    log "new: $name"
    continue
  fi
  log "sync: $name"
  mkdir -p "$dest"
  # 正本に skill.yaml を重ねる。同期先にだけあるファイルは消す
  rsync "${RSYNC_OPTS[@]}" "$SRC_DIR/$name/" "$OVERLAY_DIR/$name/" "$dest/"
done

# --- 3. dotfiles から消したスキルを同期先からも消す ---------------------------------

removed=0
if [ -f "$SYNCED_LIST" ]; then
  while IFS= read -r old; do
    # 記録が壊れていても同期先の外を消さないよう、スキル名として妥当なものだけ扱う
    [[ "$old" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || continue
    case " ${names[*]} " in *" $old "*) continue ;; esac
    [ -d "$MUSE_SKILLS_DIR/$old" ] || continue
    log "remove: ${old}（dotfiles から消えた）"
    [ "$DRY_RUN" -eq 1 ] || rm -rf "${MUSE_SKILLS_DIR:?}/$old"
    removed=$((removed + 1))
  done < "$SYNCED_LIST"
fi

if [ "$DRY_RUN" -eq 0 ]; then
  printf '%s\n' "${names[@]}" > "$SYNCED_LIST"
fi

log "done: ${#names[@]} synced, ${removed} removed -> $MUSE_SKILLS_DIR"
[ "$DRY_RUN" -eq 0 ] || log "dry-run のため、実際の変更はしていません"
