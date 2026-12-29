#!/usr/bin/env bash
#
# DB をダンプして db/ に zip 保存するヘルパー。
#
# 使い方:
#   scripts/dev/db-backup.sh           # 既定 DB (rucaro) をバックアップ
#   scripts/dev/db-backup.sh <dbname>  # 指定 DB をバックアップ
#
# 出力: db/<dbname>_YYYYMMDD.sql.zip
# 前提: `docker compose up -d` で DB コンテナが起動していること。
set -euo pipefail

export PATH="/usr/local/bin:/opt/homebrew/bin:$PATH"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
COMPOSE_FILE="$REPO_ROOT/docker-compose.yml"
DATE="$(date +%Y%m%d)"
OUT_DIR="$REPO_ROOT/db"
mkdir -p "$OUT_DIR"

dump_one() {
  local db="$1"
  local sql="$OUT_DIR/${db}_${DATE}.sql"
  local zip="$OUT_DIR/${db}_${DATE}.sql.zip"
  echo "dumping ${db} ..."
  docker compose -f "$COMPOSE_FILE" exec -T db sh -c \
    "exec mariadb-dump --protocol=tcp -h 127.0.0.1 -uroot -proot --default-character-set=utf8mb4 --single-transaction --no-tablespaces --skip-dump-date --add-drop-table ${db}" \
    > "$sql"
  ( cd "$OUT_DIR" && rm -f "$(basename "$zip")" && zip -q -9 "$(basename "$zip")" "$(basename "$sql")" && rm -f "$(basename "$sql")" )
  echo "  -> ${zip} ($(du -h "$zip" | cut -f1))"
}

if [ "$#" -eq 0 ]; then
  dump_one rucaro
else
  for db in "$@"; do dump_one "$db"; done
fi
