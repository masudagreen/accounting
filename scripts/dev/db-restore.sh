#!/usr/bin/env bash
#
# zip もしくは .sql ダンプから DB を復元するヘルパー。
#
# 使い方:
#   scripts/dev/db-restore.sh db/rucaro_20261230.sql.zip          # 既定 DB (rucaro) へ復元
#   scripts/dev/db-restore.sh <dump.sql|dump.sql.zip> [dbname]    # 指定 DB へ復元
#
# 前提: `docker compose up -d` で DB コンテナが起動していること。
# 備考:
#   - 対象 DB は一度 DROP & CREATE してクリーンに上書き復元する（DROP TABLE 無しの旧 phpMyAdmin ダンプにも対応）。
#   - RUCARO 1.48.00 未満の古いバックアップ単体を復元した場合も、現行アプリでそのまま動作するよう
#     不足カラム（軽減税率対応で追加された 2 カラム）を `IF EXISTS` / `IF NOT EXISTS` 付きで自動補完する。
set -euo pipefail

export PATH="/usr/local/bin:/opt/homebrew/bin:$PATH"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
COMPOSE_FILE="$REPO_ROOT/docker-compose.yml"

FILE="${1:?usage: $0 <dump.sql|dump.sql.zip> [dbname]}"
DB="${2:-rucaro}"
[ -f "$FILE" ] || { echo "file not found: $FILE" >&2; exit 1; }

# 起動直後で MariaDB 初期化中の場合は TCP 接続可能になるまで待機（最大 60 秒）
for _ in $(seq 1 60); do
  if docker compose -f "$COMPOSE_FILE" exec -T db \
    mariadb-admin ping --protocol=tcp -h 127.0.0.1 -uroot -proot --silent >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

# 復元先 DB をクリーンに再作成し、rucaro ユーザーに権限付与
docker compose -f "$COMPOSE_FILE" exec -T db mariadb --protocol=tcp -h 127.0.0.1 -uroot -proot \
  -e "DROP DATABASE IF EXISTS \`${DB}\`; CREATE DATABASE \`${DB}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; GRANT ALL PRIVILEGES ON \`${DB}\`.* TO 'rucaro'@'%'; FLUSH PRIVILEGES;"

echo "restoring ${FILE} -> ${DB} ..."
case "$FILE" in
  *.zip)
    unzip -p "$FILE" \
      | sed '/^CREATE DATABASE /d; /^USE /d' \
      | docker compose -f "$COMPOSE_FILE" exec -T db mariadb --protocol=tcp -h 127.0.0.1 -uroot -proot "$DB"
    ;;
  *)
    sed '/^CREATE DATABASE /d; /^USE /d' "$FILE" \
      | docker compose -f "$COMPOSE_FILE" exec -T db mariadb --protocol=tcp -h 127.0.0.1 -uroot -proot "$DB"
    ;;
esac

# 旧バージョン（1.48.00 未満）のバックアップ単体を復元した場合のスキーマ互換補完
docker compose -f "$COMPOSE_FILE" exec -T db mariadb --protocol=tcp -h 127.0.0.1 -uroot -proot "$DB" <<'SQL'
ALTER TABLE IF EXISTS accountingLogCalcJpn
  ADD COLUMN IF NOT EXISTS flagRateConsumptionTaxReduced INT UNSIGNED DEFAULT 0 AFTER numValue;

ALTER TABLE IF EXISTS accountingFSValueJpn
  ADD COLUMN IF NOT EXISTS jsonConsumptionTaxDetail LONGTEXT DEFAULT NULL AFTER jsonConsumptionTax;

UPDATE accountingFSValueJpn
SET jsonConsumptionTaxDetail = CONCAT('{"varsReduced":[],"varsOther":', jsonConsumptionTax, '}')
WHERE jsonConsumptionTaxDetail IS NULL
  AND jsonConsumptionTax IS NOT NULL
  AND jsonConsumptionTax <> '';
SQL

echo "done."
