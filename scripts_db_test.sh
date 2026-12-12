#!/usr/bin/env bash
# Recrea la BD local, aplica migraciones + seed y corre las pruebas de seguridad
set -e
DB=${DB:-pun}
sudo -u postgres psql -q -c "drop database if exists $DB" -c "create database $DB"
for f in supabase/tests/00_supabase_stub.sql supabase/migrations/*.sql supabase/seed.sql supabase/tests/10_security_test.sql; do
  sudo -u postgres psql -q -X -v ON_ERROR_STOP=1 -d $DB -f "$f" > /tmp/dbtest.out 2>&1 || { echo "ERROR en $f"; cat /tmp/dbtest.out; exit 1; }
done
tail -4 /tmp/dbtest.out
