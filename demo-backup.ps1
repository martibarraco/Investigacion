# Demo en vivo: backup y restauración con PostgreSQL
# Uso: .\demo-backup.ps1
#      .\demo-backup.ps1 -Pausa   # espera Enter entre cada paso (ideal en clase)

param(
    [switch]$Pausa
)

$ErrorActionPreference = "Stop"
$NombreContenedor = "demo-backup-db"
$Usuario = "demo"
$Base = "basedatos"
$Backup = "/backups/backup.sql"

function Mostrar-Paso {
    param([string]$Titulo, [string]$Color = "Cyan")
    Write-Host ""
    Write-Host ("=" * 60) -ForegroundColor DarkGray
    Write-Host $Titulo -ForegroundColor $Color
    Write-Host ("=" * 60) -ForegroundColor DarkGray
}

function Esperar-SiPausa {
    if ($Pausa) {
        Read-Host "Presiona Enter para continuar..."
    }
}

function Invoke-Psql {
    param([string]$Sql)
    docker exec $NombreContenedor psql -U $Usuario -d $Base -c $Sql
}

function Mostrar-Clientes {
    Write-Host ""
    Write-Host "Contenido de la tabla clientes:" -ForegroundColor Yellow
    Invoke-Psql "SELECT * FROM clientes;"
}

function Invoke-Psql-Mostrar {
    # Muestra salida aunque falle (ideal para demostrar que no hay tabla/datos)
    param([string]$Sql, [string]$Descripcion)
    Write-Host ""
    Write-Host $Descripcion -ForegroundColor Yellow
    Write-Host "SQL: $Sql" -ForegroundColor DarkGray
    $salida = docker exec $NombreContenedor psql -U $Usuario -d $Base -c $Sql 2>&1
    $salida | ForEach-Object { Write-Host $_ }
    return $LASTEXITCODE
}

function Mostrar-QueNoHayDatos {
    Write-Host ""
    Write-Host "Comprobando que la base quedo vacia de clientes..." -ForegroundColor Magenta

    Invoke-Psql-Mostrar "SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename;" `
        "Tablas que quedan en la base (deberia NO aparecer 'clientes'):"

    $exitSelect = Invoke-Psql-Mostrar "SELECT * FROM clientes;" `
        "Intentando leer clientes (PostgreSQL debe responder con ERROR):"

    if ($exitSelect -ne 0) {
        Write-Host ""
        Write-Host "  Confirmado: la tabla clientes NO existe. Los datos se perdieron." -ForegroundColor Red
    }
}

# --- Comprobar Docker ---
try {
    docker info 2>&1 | Out-Null
} catch {
    Write-Host ""
    Write-Host "Docker no está disponible. Abre Docker Desktop y espera a que inicie." -ForegroundColor Red
    Write-Host "Luego ejecuta de nuevo: .\demo-backup.ps1 -Pausa" -ForegroundColor Yellow
    exit 1
}
if ($LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "Docker no está corriendo. Abre Docker Desktop y espera a que inicie." -ForegroundColor Red
    Write-Host "Luego ejecuta de nuevo: .\demo-backup.ps1 -Pausa" -ForegroundColor Yellow
    exit 1
}

# --- Levantar PostgreSQL si hace falta ---
Write-Host "Iniciando PostgreSQL (Docker)..." -ForegroundColor Green
docker compose up -d
if ($LASTEXITCODE -ne 0) {
    docker-compose up -d
}
if ($LASTEXITCODE -ne 0) {
    Write-Host "No se pudo levantar el contenedor. Revisa Docker Desktop." -ForegroundColor Red
    exit 1
}

$intentos = 0
while ($intentos -lt 30) {
    $ok = docker exec $NombreContenedor pg_isready -U $Usuario -d $Base 2>$null
    if ($LASTEXITCODE -eq 0) { break }
    Start-Sleep -Seconds 1
    $intentos++
}
if ($intentos -ge 30) {
    Write-Host "Error: PostgreSQL no respondió a tiempo." -ForegroundColor Red
    exit 1
}

New-Item -ItemType Directory -Force -Path "backups" | Out-Null

# ========== PASO 1: Crear tabla ==========
Mostrar-Paso "PASO 1: Crear tabla clientes"
Esperar-SiPausa
Invoke-Psql @"
CREATE TABLE IF NOT EXISTS clientes (
  id INT,
  nombre VARCHAR(50)
);
"@
Write-Host "Tabla creada." -ForegroundColor Green

# ========== PASO 2: Insertar datos ==========
Mostrar-Paso "PASO 2: Insertar datos"
Esperar-SiPausa
Invoke-Psql "DELETE FROM clientes;"
Invoke-Psql "INSERT INTO clientes VALUES (1,'Juan');"
Invoke-Psql "INSERT INTO clientes VALUES (2,'María');"
Invoke-Psql "INSERT INTO clientes VALUES (3,'Pedro');"
Mostrar-Clientes

# ========== PASO 3: Backup ==========
Mostrar-Paso "PASO 3: Hacer backup (pg_dump)"
Esperar-SiPausa
Write-Host "Comando: pg_dump basedatos > backup.sql" -ForegroundColor DarkGray
docker exec $NombreContenedor pg_dump -U $Usuario -d $Base -f $Backup
if ($LASTEXITCODE -ne 0) { throw "pg_dump falló" }
Copy-Item -Force "backups\backup.sql" "backups\backup-demo.sql" -ErrorAction SilentlyContinue
Write-Host "Backup guardado en: backups\backup.sql" -ForegroundColor Green
Get-Item "backups\backup.sql" | Select-Object Name, Length, LastWriteTime

# ========== PASO 4: Borrar todo ==========
Mostrar-Paso "PASO 4: BORRAR TODO" "Red"
Esperar-SiPausa
Write-Host "Antes del DROP - ultima vez que existen los datos:" -ForegroundColor DarkYellow
Mostrar-Clientes
Write-Host ""
Write-Host "Ejecutando: DROP TABLE clientes;" -ForegroundColor Red
Invoke-Psql "DROP TABLE clientes;"
Write-Host ""
Write-Host "  *** Perdimos la informacion ***" -ForegroundColor White -BackgroundColor DarkRed
Write-Host ""
Mostrar-QueNoHayDatos
Esperar-SiPausa

# ========== PASO 5: Restaurar ==========
Mostrar-Paso "PASO 5: Restaurar backup (psql < backup.sql)"
Esperar-SiPausa
Write-Host "Comando: psql basedatos < backup.sql" -ForegroundColor DarkGray
docker exec -i $NombreContenedor psql -U $Usuario -d $Base -f $Backup
if ($LASTEXITCODE -ne 0) { throw "Restauración falló" }
Write-Host ""
Write-Host "  *** Recuperamos la base ***" -ForegroundColor Green -BackgroundColor Black
Write-Host ""
Mostrar-Clientes

Mostrar-Paso "Demo completada" "Green"
Write-Host "Para repetir: .\demo-backup.ps1 -Pausa" -ForegroundColor DarkGray
Write-Host "Para detener:  docker compose down" -ForegroundColor DarkGray
