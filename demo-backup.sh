#!/usr/bin/env bash
# Demo en vivo: backup y restauración (Linux/Mac/Git Bash)
# Uso: ./demo-backup.sh
#      PAUSA=1 ./demo-backup.sh

set -euo pipefail

CONTAINER="demo-backup-db"
USER="demo"
DB="basedatos"
BACKUP="/backups/backup.sql"

esperar() {
  if [[ "${PAUSA:-}" == "1" ]]; then
    read -r -p "Presiona Enter para continuar..."
  fi
}

paso() {
  echo ""
  echo "============================================================"
  echo "$1"
  echo "============================================================"
}

psql_cmd() {
  docker exec "$CONTAINER" psql -U "$USER" -d "$DB" -c "$1"
}

mostrar_clientes() {
  echo ""
  echo "Contenido de la tabla clientes:"
  psql_cmd "SELECT * FROM clientes;"
}

echo "Iniciando PostgreSQL (Docker)..."
docker compose up -d
mkdir -p backups

for i in {1..30}; do
  docker exec "$CONTAINER" pg_isready -U "$USER" -d "$DB" &>/dev/null && break
  sleep 1
done

paso "PASO 1: Crear tabla clientes"
esperar
psql_cmd "CREATE TABLE IF NOT EXISTS clientes (id INT, nombre VARCHAR(50));"

paso "PASO 2: Insertar datos"
esperar
psql_cmd "DELETE FROM clientes;"
psql_cmd "INSERT INTO clientes VALUES (1,'Juan');"
psql_cmd "INSERT INTO clientes VALUES (2,'María');"
psql_cmd "INSERT INTO clientes VALUES (3,'Pedro');"
mostrar_clientes

paso "PASO 3: Hacer backup (pg_dump basedatos > backup.sql)"
esperar
echo "Comando: pg_dump $DB > backup.sql"
docker exec "$CONTAINER" pg_dump -U "$USER" -d "$DB" -f "$BACKUP"
ls -la backups/backup.sql

paso "PASO 4: BORRAR TODO"
esperar
echo "Antes del DROP - ultima vez que existen los datos:"
mostrar_clientes
echo ""
echo "Ejecutando: DROP TABLE clientes;"
psql_cmd "DROP TABLE clientes;"
echo ""
echo "  *** Perdimos la información ***"
echo ""
echo "Tablas que quedan (no debe aparecer clientes):"
psql_cmd "SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename;"
echo ""
echo "Intentando SELECT (debe fallar con ERROR):"
docker exec "$CONTAINER" psql -U "$USER" -d "$DB" -c "SELECT * FROM clientes;" || true
echo ""
echo "Confirmado: la tabla clientes NO existe."
esperar

paso "PASO 5: Restaurar backup (psql basedatos < backup.sql)"
esperar
docker exec "$CONTAINER" psql -U "$USER" -d "$DB" -f "$BACKUP"
echo ""
echo "  *** Recuperamos la base ***"
echo ""
mostrar_clientes

paso "Demo completada"
