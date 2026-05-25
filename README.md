# Demo en vivo: Backup y restauración (PostgreSQL)

Demostración para clase: crear datos → backup → borrar todo → recuperar.

## Requisitos

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) instalado y en ejecución

No necesitas instalar PostgreSQL en Windows: todo corre dentro de Docker.

## Ejecución rápida (recomendada)

En PowerShell, desde esta carpeta:

```powershell
.\demo-backup.ps1 -Pausa
```

`-Pausa` hace que espere Enter entre cada paso (ideal para presentar en clase).

Sin pausas (todo seguido):

```powershell
.\demo-backup.ps1
```

## Qué hace el demo (los 5 pasos)

| Paso | Acción | Comando equivalente |
|------|--------|---------------------|
| 1 | Crear tabla `clientes` | `CREATE TABLE clientes (...)` |
| 2 | Insertar filas | `INSERT INTO clientes VALUES (1,'Juan');` |
| 3 | Backup | `pg_dump basedatos > backup.sql` |
| 4 | Borrar tabla | `DROP TABLE clientes;` → *"Perdimos la información"* |
| 5 | Restaurar | `psql basedatos < backup.sql` → *"Recuperamos la base"* |

El archivo de backup queda en `backups/backup.sql` (visible en el explorador de archivos).

## Presentación manual (comandos para la pizarra)

Si prefieres escribir los comandos tú mismo en clase:

```powershell
# 1. Levantar la base
docker compose up -d

# 2. Entrar a psql dentro del contenedor
docker exec -it demo-backup-db psql -U demo -d basedatos
```

Dentro de `psql`:

```sql
CREATE TABLE clientes (id INT, nombre VARCHAR(50));
INSERT INTO clientes VALUES (1,'Juan');
SELECT * FROM clientes;
```

Salir con `\q`, luego en PowerShell:

```powershell
# Backup
docker exec demo-backup-db pg_dump -U demo -d basedatos -f /backups/backup.sql

# Borrar (impacto)
docker exec demo-backup-db psql -U demo -d basedatos -c "DROP TABLE clientes;"

# Restaurar
docker exec demo-backup-db psql -U demo -d basedatos -f /backups/backup.sql

# Verificar
docker exec demo-backup-db psql -U demo -d basedatos -c "SELECT * FROM clientes;"
```

## Detener el entorno

```powershell
docker compose down
```

## Credenciales (solo demo local)

| Campo    | Valor      |
|----------|------------|
| Usuario  | `demo`     |
| Contraseña | `demo123` |
| Base     | `basedatos` |
| Puerto (host) | no expuesto (solo `docker exec`) |

## Alternativa MySQL

Si el curso exige MySQL, los pasos son los mismos cambiando:

- `pg_dump` → `mysqldump basedatos > backup.sql`
- `psql ... < backup.sql` → `mysql basedatos < backup.sql`

Este repo usa PostgreSQL por ser el ejemplo del enunciado.
