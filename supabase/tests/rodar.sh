#!/usr/bin/env bash
# Cria um Postgres descartável, aplica o stub + migrações e roda os testes pgTAP.
# Precisa de: postgresql e pgtap (ex.: apt-get install postgresql-16 postgresql-16-pgtap).
# Não toca em nenhum banco existente nem no Supabase.
set -euo pipefail
SUPA="$(cd "$(dirname "$0")/.." && pwd)"
BIN="${PGBIN:-$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)}"
[ -x "$BIN/initdb" ] || { echo "Postgres não encontrado (defina PGBIN)"; exit 1; }

T="$(mktemp -d)"
COMO=()
[ "$(id -u)" = 0 ] && COMO=(runuser -u postgres --)
limpar() { "${COMO[@]}" "$BIN/pg_ctl" -D "$T/dados" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$T"; }
trap limpar EXIT

cp -r "$SUPA/migrations" "$SUPA/tests" "$T/"
[ "$(id -u)" = 0 ] && chown -R postgres "$T"
cd "$T"
"${COMO[@]}" "$BIN/initdb" -D "$T/dados" -U postgres -E UTF8 --locale=C.UTF-8 -A trust >/dev/null
"${COMO[@]}" "$BIN/pg_ctl" -D "$T/dados" -o "-k $T -c listen_addresses=''" -l "$T/log" -w start >/dev/null
P=("${COMO[@]}" "$BIN/psql" -X -q -h "$T" -U postgres -d postgres -v ON_ERROR_STOP=1)

"${P[@]}" -f tests/_stub_supabase.sql
for m in migrations/*.sql; do
  "${P[@]}" -1 -c 'set role dono' -f "$m"
done
"${P[@]}" -c 'create schema extensions; create extension pgtap schema extensions;
              grant usage on schema extensions to anon, authenticated, service_role, dono;'

total=0; falhas=0
for t in tests/[0-9]*.sql; do
  if ! saida="$("${P[@]}" -At -f "$t" 2>&1)"; then
    echo "$saida"; echo "ERRO ao executar $t"; exit 1
  fi
  ok=$(grep -c '^ok ' <<<"$saida" || true)
  nok=$(grep -c '^not ok ' <<<"$saida" || true)
  # "Looks like..." = número de testes diferente do planejado
  if [ "$nok" != 0 ] || grep -q 'Looks like' <<<"$saida"; then
    grep -v '^ok ' <<<"$saida"; falhas=$((falhas + 1))
  fi
  total=$((total + ok))
  echo "$(basename "$t"): $ok ok, $nok falhas"
done
echo "TOTAL: $total testes passaram; arquivos com problema: $falhas"
[ "$falhas" = 0 ]
