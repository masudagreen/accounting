# RUCARO Accounting (Docker 環境)

RUCARO 会計をローカル Docker（PHP 8.6 / Apache + MariaDB 13 + phpMyAdmin）で運用するためのリポジトリです。

DB コンテナはあえて Docker Volume による永続化を行わず、**起動時に最新の `.sql.zip` からリストアし、作業終了時に `.sql.zip` へバックアップして停止する**運用としています。

---

## 1. サービス・ポート一覧

| サービス | URL / 接続先 | 用途 |
|---|---|---|
| **RUCARO（アプリ本体）** | http://localhost:8080/ | 会計 Web UI |
| **phpMyAdmin** | http://localhost:8081/ | DB 閲覧・手動操作（`root` / `root` または `rucaro` / `rucaro`） |
| **MariaDB** | `localhost:3306` | DB 名: `rucaro`（コンテナ間通信ホスト名: `db`） |

---

## 2. 基本的な使い方（日常フロー）

### ① 起動と最新データのリストア

```bash
docker compose up -d
scripts/dev/db-restore.sh db/<最新のバックアップ>.sql.zip
```

リストア完了後、http://localhost:8080/ からログインして利用します。

### ② 作業後のバックアップと停止

**※ `docker compose down` を行うとコンテナ内の DB は消去されるため、データを更新した日は停止前に必ずバックアップを実行してください。**

```bash
scripts/dev/db-backup.sh
docker compose down
```

- `db/rucaro_YYYYMMDD.sql.zip` が出力されます（同日に再実行した場合は最新の内容で上書き更新されます）。
- `db/*.sql` および `db/*.sql.zip` は `.gitignore` により Git 管理対象外となっています。

---

## 3. ヘルパースクリプト詳細

### `scripts/dev/db-restore.sh`（DB リストア）

```bash
# 既定の DB（rucaro）へ復元（.sql.zip / .sql の両方に対応）
scripts/dev/db-restore.sh db/rucaro_20261230.sql.zip
scripts/dev/db-restore.sh /path/to/backup.sql

# 復元先の DB 名を明示指定する場合（第2引数）
scripts/dev/db-restore.sh db/rucaro_20261230.sql.zip rucaro
```

- 復元前に対象 DB をクリーンに再作成（`DROP DATABASE IF EXISTS` → `CREATE DATABASE`）するため、既存テーブルが残っていてもエラーにならずきれいに上書き復元されます。
- コンテナ起動直後で MariaDB が初期化中の場合も、接続可能になるまで自動で待機してから復元します。
- RUCARO `1.48.00` 未満（2019年10月の軽減税率対応以前）に取得された古いバックアップ単体をリストアした場合でも、不足する 2 カラム（`accountingLogCalcJpn.flagRateConsumptionTaxReduced` / `accountingFSValueJpn.jsonConsumptionTaxDetail`）を自動補完するため、現行アプリでそのまま閲覧・利用できます。

### `scripts/dev/db-backup.sh`（DB バックアップ）

```bash
# 既定の DB（rucaro）を db/rucaro_YYYYMMDD.sql.zip に保存
scripts/dev/db-backup.sh

# バックアップ対象の DB 名を明示指定する場合
scripts/dev/db-backup.sh rucaro
```

- `mysqldump`（`utf8mb4` / `--single-transaction` / `--add-drop-table`）でダンプし、`.sql.zip` に圧縮して `db/` 配下に保存します。
- 出力される `.sql.zip` は標準の SQL ダンプのため、phpMyAdmin の「インポート」画面とも互換性があります。
