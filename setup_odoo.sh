#!/usr/bin/env bash
# =============================================================================
# setup_uf1887.sh - VERSIÓN FINAL COMPLETA (DEV + QA + PROD)
# =============================================================================

set -euo pipefail

BASE_DIR="${1:-.}/UF1887_LAB"
ENVS=("dev" "qa" "prod")
PROJECT_PREFIX="uf1887"


echo "Creando proyecto en: ${BASE_DIR}"
echo "--------------------------------------------"

# ---------------------------------------------------------------------------
# sed portable
# ---------------------------------------------------------------------------
portable_sed() {
    if sed --version >/dev/null 2>&1; then
        sed -i "$@"
    else
        sed -i '' "$@"
    fi
}

# ---------------------------------------------------------------------------
# 1. Estructura
# ---------------------------------------------------------------------------
for env in "${ENVS[@]}"; do
    mkdir -p "${BASE_DIR}/secrets/${env}"
    mkdir -p "${BASE_DIR}/config/${env}"
    mkdir -p "${BASE_DIR}/addons/${env}"
    mkdir -p "${BASE_DIR}/backups/${env}"
    mkdir -p "${BASE_DIR}/scripts"
   
done

echo "✓ Directorios creados"

# ---------------------------------------------------------------------------
# 2. Secretos con permisos 644
# ---------------------------------------------------------------------------
for env in "${ENVS[@]}"; do
    touch "${BASE_DIR}/secrets/${env}/postgres_password"
    chmod 644 "${BASE_DIR}/secrets/${env}/postgres_password"
    
    touch "${BASE_DIR}/secrets/${env}/odoo_admin_password"
    chmod 644 "${BASE_DIR}/secrets/${env}/odoo_admin_password"
    
    chmod 700 "${BASE_DIR}/secrets/${env}"
done

echo "✓ Secretos creados (permisos 644)"

# ---------------------------------------------------------------------------
# 3. Docker Compose
# ---------------------------------------------------------------------------

# DEV
cat > "${BASE_DIR}/docker-compose.dev.yml" <<'YAML'
secrets:
  postgres_password:
    file: ./secrets/dev/postgres_password
  odoo_admin_password:
    file: ./secrets/dev/odoo_admin_password

services:
  odoo:
    image: odoo:18.0
    container_name: odoo-dev
    restart: unless-stopped
    depends_on:
      postgres:
        condition: service_healthy
    ports:
      - "8069:8069"
    secrets:
      - postgres_password
      - odoo_admin_password
    volumes:
      - odoo-data-dev:/var/lib/odoo
      - ./config/dev/odoo.conf:/etc/odoo/odoo.conf:ro
      - ./addons/dev:/mnt/extra-addons:ro
      - ./scripts/entrypoint.sh:/entrypoint-custom.sh:ro
    entrypoint: ["/bin/bash", "/entrypoint-custom.sh"]
    networks:
      - odoo-net-dev

  postgres:
    image: postgres:16-alpine
    container_name: postgres-dev
    restart: unless-stopped
    environment:
      POSTGRES_DB: odoo_dev
      POSTGRES_USER: odoo_dev
      POSTGRES_PASSWORD_FILE: /run/secrets/postgres_password
    secrets:
      - postgres_password
    volumes:
      - postgres-data-dev:/var/lib/postgresql/data
    networks:
      - odoo-net-dev
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U odoo_dev -d odoo_dev"]
      interval: 10s
      timeout: 5s
      retries: 5

  
volumes:
  odoo-data-dev:
  postgres-data-dev:

networks:
  odoo-net-dev:
YAML

# QA
cat > "${BASE_DIR}/docker-compose.qa.yml" <<'YAML'
secrets:
  postgres_password:
    file: ./secrets/qa/postgres_password
  odoo_admin_password:
    file: ./secrets/qa/odoo_admin_password

services:
  odoo:
    image: odoo:18.0
    container_name: odoo-qa
    restart: unless-stopped
    depends_on:
      postgres:
        condition: service_healthy
    ports:
      - "8070:8069"
    secrets:
      - postgres_password
      - odoo_admin_password
    volumes:
      - odoo-data-qa:/var/lib/odoo
      - ./config/qa/odoo.conf:/etc/odoo/odoo.conf:ro
      - ./addons/qa:/mnt/extra-addons:ro
      - ./scripts/entrypoint.sh:/entrypoint-custom.sh:ro
    entrypoint: ["/bin/bash", "/entrypoint-custom.sh"]
    networks:
      - odoo-net-qa

  postgres:
    image: postgres:16-alpine
    container_name: postgres-qa
    restart: unless-stopped
    environment:
      POSTGRES_DB: odoo_qa
      POSTGRES_USER: odoo_qa
      POSTGRES_PASSWORD_FILE: /run/secrets/postgres_password
    secrets:
      - postgres_password
    volumes:
      - postgres-data-qa:/var/lib/postgresql/data
    networks:
      - odoo-net-qa
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U odoo_qa -d odoo_qa"]
      interval: 10s
      timeout: 5s
      retries: 5

  
volumes:
  odoo-data-qa:
  postgres-data-qa:

networks:
  odoo-net-qa:
YAML

# PROD
cat > "${BASE_DIR}/docker-compose.prod.yml" <<'YAML'
secrets:
  postgres_password:
    file: ./secrets/prod/postgres_password
  odoo_admin_password:
    file: ./secrets/prod/odoo_admin_password

services:
  odoo:
    image: odoo:18.0
    container_name: odoo-prod
    restart: unless-stopped
    depends_on:
      postgres:
        condition: service_healthy
    ports:
      - "8071:8069"
    secrets:
      - postgres_password
      - odoo_admin_password
    volumes:
      - odoo-data-prod:/var/lib/odoo
      - ./config/prod/odoo.conf:/etc/odoo/odoo.conf:ro
      - ./addons/prod:/mnt/extra-addons:ro
      - ./scripts/entrypoint.sh:/entrypoint-custom.sh:ro
    entrypoint: ["/bin/bash", "/entrypoint-custom.sh"]
    networks:
      - odoo-net-prod

  postgres:
    image: postgres:16-alpine
    container_name: postgres-prod
    restart: unless-stopped
    environment:
      POSTGRES_DB: odoo_prod
      POSTGRES_USER: odoo_prod
      POSTGRES_PASSWORD_FILE: /run/secrets/postgres_password
    secrets:
      - postgres_password
    volumes:
      - postgres-data-prod:/var/lib/postgresql/data
    networks:
      - odoo-net-prod
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U odoo_prod -d odoo_prod"]
      interval: 10s
      timeout: 5s
      retries: 5

  
volumes:
  odoo-data-prod:
  postgres-data-prod:

networks:
  odoo-net-prod:
YAML

echo "✓ Docker Compose creado (DEV/QA/PROD)"

# ---------------------------------------------------------------------------
# 4. odoo.conf con permisos 644
# ---------------------------------------------------------------------------
for env in "${ENVS[@]}"; do
    cat > "${BASE_DIR}/config/${env}/odoo.conf" <<CONF
[options]
db_host     = postgres
db_port     = 5432
db_name     = odoo_${env}
db_user     = odoo_${env}

admin_passwd = PLACEHOLDER_SECRET

http_port   = 8069
workers     = 0
addons_path = /mnt/extra-addons,/usr/lib/python3/dist-packages/odoo/addons
log_level   = info
logfile     = False
list_db     = True
CONF
    chmod 644 "${BASE_DIR}/config/${env}/odoo.conf"
done

echo "✓ odoo.conf creado (permisos 644)"

# ---------------------------------------------------------------------------
# 5. Entrypoint Personalizado Odoo - Lee config de odoo.conf (funciona para todos)
# ---------------------------------------------------------------------------
cat > "${BASE_DIR}/scripts/entrypoint.sh" <<'SCRIPT'
#!/bin/bash
set -e

echo "=== Entrypoint Personalizado - Odoo ==="

# Inyectar admin_passwd desde Docker Secret
if [ -f /run/secrets/odoo_admin_password ]; then
    ADMIN_PASS=$(cat /run/secrets/odoo_admin_password)
    echo "✓ Admin password cargada (${#ADMIN_PASS} caracteres)"
    sed "s/PLACEHOLDER_SECRET/${ADMIN_PASS}/" /etc/odoo/odoo.conf > /tmp/odoo.conf
else
    echo "⚠ No se encontró admin password"
    cp /etc/odoo/odoo.conf /tmp/odoo.conf
fi

# Leer password de PostgreSQL
if [ -f /run/secrets/postgres_password ]; then
    DB_PASSWORD=$(cat /run/secrets/postgres_password)
    echo "✓ DB password cargada (${#DB_PASSWORD} caracteres)"
else
    echo "✗ No se encontró postgres password"
    exit 1
fi

# Leer configuración de odoo.conf (funciona para cualquier entorno)
DB_HOST=$(grep "^db_host" /etc/odoo/odoo.conf | awk '{print $3}' | tr -d ' ')
DB_PORT=$(grep "^db_port" /etc/odoo/odoo.conf | awk '{print $3}' | tr -d ' ')
DB_NAME=$(grep "^db_name" /etc/odoo/odoo.conf | awk '{print $3}' | tr -d ' ')
DB_USER=$(grep "^db_user" /etc/odoo/odoo.conf | awk '{print $3}' | tr -d ' ')

echo "Configuración detectada:"
echo "  Host: $DB_HOST"
echo "  Puerto: $DB_PORT"
echo "  Base de datos: $DB_NAME"
echo "  Usuario: $DB_USER"

# Esperar a que PostgreSQL esté listo
echo "=== Esperando PostgreSQL ==="
MAX_TRIES=30
TRIES=0
until PGPASSWORD="${DB_PASSWORD}" psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" -c '\q' 2>/dev/null; do
    TRIES=$((TRIES + 1))
    if [ $TRIES -ge $MAX_TRIES ]; then
        echo "✗ PostgreSQL no responde después de $MAX_TRIES intentos"
        exit 1
    fi
    echo "PostgreSQL no disponible, esperando... ($TRIES/$MAX_TRIES)"
    sleep 2
done
echo "✓ PostgreSQL listo"

# Verificar si la BD necesita inicialización
echo "=== Verificando estado de la BD ==="
TABLE_COUNT=$(PGPASSWORD="${DB_PASSWORD}" psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" -t -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='public';" 2>/dev/null | tr -d ' ')

if [ "$TABLE_COUNT" = "0" ] || [ -z "$TABLE_COUNT" ]; then
    echo "⚠ Base de datos vacía, inicializando con módulo base..."
    echo "   Esto puede tardar 1-2 minutos..."

    # ── FIX: se añaden --without-demo y --load-language ──────────────────────
    odoo \
        --config=/tmp/odoo.conf \
        --db_password="${DB_PASSWORD}" \
        -i base \
        --stop-after-init \
        --without-demo=all \
        --load-language=es_ES
    # ─────────────────────────────────────────────────────────────────────────

    echo "✓ Base de datos inicializada"

    # ── FIX: actualizar contraseña del usuario admin desde Docker Secret ──────
    # Odoo crea el usuario admin con password "admin" por defecto al hacer -i base.
    # Aquí la sobreescribimos con la misma clave que se usa como master password,
    # que ya proviene del secret odoo_admin_password.
    # Odoo detectará en el primer login que es texto plano y la hasheará solo.
    echo "=== Actualizando contraseña del usuario admin ==="

    # Escapar caracteres especiales para SQL
    ADMIN_PASS_ESCAPED=$(printf '%s' "${ADMIN_PASS}" | sed "s/'/''/g")

    PGPASSWORD="${DB_PASSWORD}" psql \
        -h "$DB_HOST" \
        -p "$DB_PORT" \
        -U "$DB_USER" \
        -d "$DB_NAME" \
        -c "UPDATE res_users SET password = '${ADMIN_PASS_ESCAPED}' WHERE login = 'admin';"

    echo "✓ Contraseña del usuario admin actualizada correctamente"
    # ─────────────────────────────────────────────────────────────────────────

else
    echo "✓ Base de datos ya inicializada ($TABLE_COUNT tablas)"
fi

# Iniciar Odoo en modo normal
echo "=== Iniciando Odoo ==="
exec odoo \
    --config=/tmp/odoo.conf \
    --db_password="${DB_PASSWORD}"
SCRIPT

chmod +x "${BASE_DIR}/scripts/entrypoint.sh"
echo "✓ Entrypoint creado y ejecutable"

# ---------------------------------------------------------------------------
# 6. .gitignore
# ---------------------------------------------------------------------------
cat > "${BASE_DIR}/.gitignore" <<'IGNORE'
secrets/
backups/
*.log
__pycache__/
*.pyc
.DS_Store
IGNORE

echo "✓ .gitignore creado"

# ---------------------------------------------------------------------------
# 7. Scripts helper para TODOS los entornos
#    (usan PROJECT_PREFIX="uf1887" para separar proyectos compose)
# ---------------------------------------------------------------------------

# DEV
cat > "${BASE_DIR}/start-dev.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
docker compose -p "${PROJECT_PREFIX}-dev" -f docker-compose.dev.yml up -d
echo ""
echo "✓ Odoo DEV iniciando..."
echo "  La primera vez puede tardar 1-2 minutos en inicializar la BD"
echo ""
echo "  Ver logs: ./logs-dev.sh"
echo "  Acceder: http://localhost:8069"
HELPER

cat > "${BASE_DIR}/stop-dev.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
docker compose -p "${PROJECT_PREFIX}-dev" -f docker-compose.dev.yml down
echo "✓ Odoo DEV detenido"
HELPER

cat > "${BASE_DIR}/logs-dev.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
docker compose -p "${PROJECT_PREFIX}-dev" -f docker-compose.dev.yml logs -f
HELPER

cat > "${BASE_DIR}/restart-dev.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
docker compose -p "${PROJECT_PREFIX}-dev" -f docker-compose.dev.yml restart
echo "✓ Odoo DEV reiniciado"
HELPER

cat > "${BASE_DIR}/clean-dev.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
echo "⚠️  Esto eliminará contenedores Y datos de DEV"
read -p "¿Estás seguro? [y/N]: " confirm
if [[ "\$confirm" =~ ^[Yy]\$ ]]; then
    docker compose -p "${PROJECT_PREFIX}-dev" -f docker-compose.dev.yml down -v
    echo "✓ Limpieza completa de DEV realizada"
fi
HELPER

# QA
cat > "${BASE_DIR}/start-qa.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
docker compose -p "${PROJECT_PREFIX}-qa" -f docker-compose.qa.yml up -d
echo ""
echo "✓ Odoo QA iniciando..."
echo "  La primera vez puede tardar 1-2 minutos en inicializar la BD"
echo ""
echo "  Ver logs: ./logs-qa.sh"
echo "  Acceder: http://localhost:8070"
HELPER

cat > "${BASE_DIR}/stop-qa.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
docker compose -p "${PROJECT_PREFIX}-qa" -f docker-compose.qa.yml down
echo "✓ Odoo QA detenido"
HELPER

cat > "${BASE_DIR}/logs-qa.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
docker compose -p "${PROJECT_PREFIX}-qa" -f docker-compose.qa.yml logs -f
HELPER

cat > "${BASE_DIR}/restart-qa.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
docker compose -p "${PROJECT_PREFIX}-qa" -f docker-compose.qa.yml restart
echo "✓ Odoo QA reiniciado"
HELPER

cat > "${BASE_DIR}/clean-qa.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
echo "⚠️  Esto eliminará contenedores Y datos de QA"
read -p "¿Estás seguro? [y/N]: " confirm
if [[ "\$confirm" =~ ^[Yy]\$ ]]; then
    docker compose -p "${PROJECT_PREFIX}-qa" -f docker-compose.qa.yml down -v
    echo "✓ Limpieza completa de QA realizada"
fi
HELPER

# PROD
cat > "${BASE_DIR}/start-prod.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
docker compose -p "${PROJECT_PREFIX}-prod" -f docker-compose.prod.yml up -d
echo ""
echo "✓ Odoo PROD iniciando..."
echo "  La primera vez puede tardar 1-2 minutos en inicializar la BD"
echo ""
echo "  Ver logs: ./logs-prod.sh"
echo "  Acceder: http://localhost:8071"
HELPER

cat > "${BASE_DIR}/stop-prod.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
docker compose -p "${PROJECT_PREFIX}-prod" -f docker-compose.prod.yml down
echo "✓ Odoo PROD detenido"
HELPER

cat > "${BASE_DIR}/logs-prod.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
docker compose -p "${PROJECT_PREFIX}-prod" -f docker-compose.prod.yml logs -f
HELPER

cat > "${BASE_DIR}/restart-prod.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
docker compose -p "${PROJECT_PREFIX}-prod" -f docker-compose.prod.yml restart
echo "✓ Odoo PROD reiniciado"
HELPER

cat > "${BASE_DIR}/clean-prod.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
echo "⚠️  Esto eliminará contenedores Y datos de PROD"
read -p "¿Estás COMPLETAMENTE seguro? [y/N]: " confirm
if [[ "\$confirm" =~ ^[Yy]\$ ]]; then
    docker compose -p "${PROJECT_PREFIX}-prod" -f docker-compose.prod.yml down -v
    echo "✓ Limpieza completa de PROD realizada"
fi
HELPER

# Shells
cat > "${BASE_DIR}/shell-odoo-dev.sh" <<'HELPER'
#!/bin/bash
docker exec -it odoo-dev /bin/bash
HELPER

cat > "${BASE_DIR}/shell-odoo-qa.sh" <<'HELPER'
#!/bin/bash
docker exec -it odoo-qa /bin/bash
HELPER

cat > "${BASE_DIR}/shell-odoo-prod.sh" <<'HELPER'
#!/bin/bash
docker exec -it odoo-prod /bin/bash
HELPER

cat > "${BASE_DIR}/shell-postgres-dev.sh" <<'HELPER'
#!/bin/bash
docker exec -it postgres-dev psql -U odoo_dev -d odoo_dev
HELPER

cat > "${BASE_DIR}/shell-postgres-qa.sh" <<'HELPER'
#!/bin/bash
docker exec -it postgres-qa psql -U odoo_qa -d odoo_qa
HELPER

cat > "${BASE_DIR}/shell-postgres-prod.sh" <<'HELPER'
#!/bin/bash
docker exec -it postgres-prod psql -U odoo_prod -d odoo_prod
HELPER



# Status general
cat > "${BASE_DIR}/status.sh" <<HELPER
#!/bin/bash
cd "\$(dirname "\$0")"
echo "═══════════════════════════════════════"
echo "Estado de TODOS los entornos"
echo "═══════════════════════════════════════"
echo ""

echo "DEV:"
if docker compose -p "${PROJECT_PREFIX}-dev" -f docker-compose.dev.yml ps --quiet 2>/dev/null | grep -q .; then
  docker compose -p "${PROJECT_PREFIX}-dev" -f docker-compose.dev.yml ps
else
  echo "  No iniciado"
fi
echo ""

echo "QA:"
if docker compose -p "${PROJECT_PREFIX}-qa" -f docker-compose.qa.yml ps --quiet 2>/dev/null | grep -q .; then
  docker compose -p "${PROJECT_PREFIX}-qa" -f docker-compose.qa.yml ps
else
  echo "  No iniciado"
fi
echo ""

echo "PROD:"
if docker compose -p "${PROJECT_PREFIX}-prod" -f docker-compose.prod.yml ps --quiet 2>/dev/null | grep -q .; then
  docker compose -p "${PROJECT_PREFIX}-prod" -f docker-compose.prod.yml ps
else
  echo "  No iniciado"
fi
HELPER

chmod +x "${BASE_DIR}"/*.sh
echo "✓ Scripts de ayuda creados para DEV, QA y PROD"

# ---------------------------------------------------------------------------
# 8. README
# ---------------------------------------------------------------------------
cat > "${BASE_DIR}/README.md" <<'README'
# UF1887_LAB - Odoo Multi-Entorno

## ⚡ Inicio Rápido

### 1. Configurar secretos
```bash
# Generar contraseñas seguras
openssl rand -base64 32

# DEV
echo "TU_PASSWORD_POSTGRES" > secrets/dev/postgres_password
echo "TU_PASSWORD_ADMIN" > secrets/dev/odoo_admin_password

# QA
echo "TU_PASSWORD_POSTGRES" > secrets/qa/postgres_password
echo "TU_PASSWORD_ADMIN" > secrets/qa/odoo_admin_password

# PROD
echo "TU_PASSWORD_POSTGRES" > secrets/prod/postgres_password
echo "TU_PASSWORD_ADMIN" > secrets/prod/odoo_admin_password
```

### 2. Levantar entorno
```bash
# Desarrollo
./start-dev.sh

# QA
./start-qa.sh

# Producción
./start-prod.sh
```

**IMPORTANTE**: La primera vez tardará 1-2 minutos en inicializar la base de datos.

### 3. Acceder

- **DEV**: http://localhost:8069
- **QA**: http://localhost:8070  
- **PROD**: http://localhost:8071

**Usuario**: `admin`  
**Contraseña**: La configurada en `secrets/{env}/odoo_admin_password`


## 🛠️ Comandos por Entorno

### DEV
```bash
./start-dev.sh       # Iniciar
./stop-dev.sh        # Parar
./logs-dev.sh        # Ver logs
./restart-dev.sh     # Reiniciar
./clean-dev.sh       # Limpiar (¡elimina datos!)
./shell-odoo-dev.sh      # Shell en Odoo
./shell-postgres-dev.sh  # psql en PostgreSQL
```

### QA
```bash
./start-qa.sh
./stop-qa.sh
./logs-qa.sh
./restart-qa.sh
./clean-qa.sh
./shell-odoo-qa.sh
./shell-postgres-qa.sh
```

### PROD
```bash
./start-prod.sh
./stop-prod.sh
./logs-prod.sh
./restart-prod.sh
./clean-prod.sh
./shell-odoo-prod.sh
./shell-postgres-prod.sh
```

### General
```bash
./status.sh          # Ver estado de TODOS los entornos
```

## 🔧 PostgreSQL

PostgreSQL **NO está expuesto** al host. Solo accesible desde la red interna Docker.
```bash
# Acceder a PostgreSQL DEV
./shell-postgres-dev.sh

# Acceder a PostgreSQL QA
./shell-postgres-qa.sh

# Acceder a PostgreSQL PROD
./shell-postgres-prod.sh
```

Comandos útiles en psql:
```sql
\l          -- Listar bases de datos
\dt         -- Listar tablas
\du         -- Listar usuarios
\q          -- Salir
```

## 🔒 Seguridad

| Entorno       | Puerto Odoo | PostgreSQL    | Acceso BD desde host |
|---------------|-------------|---------------|----------------------|
| DEV           | 8069        | No expuesto   | ❌ No (solo Docker)  |
| QA            | 8070        | No expuesto   | ❌ No (solo Docker)  |
| PROD          | 8071        | No expuesto   | ❌ No (solo Docker)  |

✅ **Contraseñas en Docker Secrets** (nunca en texto plano)  
✅ **PostgreSQL aislado** en red interna  
✅ **Inicialización automática** de BD  
✅ **secrets/ excluido** de Git  

## 🐛 Troubleshooting

### Ver estado de todos los entornos
```bash
./status.sh
```

### Contenedor reiniciándose
```bash
# Ver logs del entorno problemático
./logs-dev.sh    # o logs-qa.sh, logs-prod.sh
```

### Limpiar y empezar de nuevo
```bash
# DEV
./clean-dev.sh
./start-dev.sh

# QA
./clean-qa.sh
./start-qa.sh

# PROD (¡CUIDADO!)
./clean-prod.sh
./start-prod.sh
```

## 📦 Estructura
```
UF1887_LAB/
├── docker-compose.dev.yml
├── docker-compose.qa.yml
├── docker-compose.prod.yml
├── secrets/
│   ├── dev/
│   ├── qa/
│   └── prod/
├── config/
│   ├── dev/odoo.conf
│   ├── qa/odoo.conf
│   └── prod/odoo.conf
├── addons/
│   ├── dev/
│   ├── qa/
│   └── prod/
├── backups/
├── scripts/
│   └── entrypoint.sh (genérico para todos los entornos)
└── *.sh (scripts para cada entorno)
```
README

echo "✓ README creado"

# ---------------------------------------------------------------------------
# 9. Configurar secretos
# ---------------------------------------------------------------------------
echo "--------------------------------------------"
echo "Configuración de contraseñas"
echo "--------------------------------------------"

for env in "${ENVS[@]}"; do
    echo ""
    echo "Entorno: ${env^^}"
    
    while true; do
        read -r -s -p "  postgres_password: " pg_pass
        echo ""
        if [ -n "${pg_pass}" ]; then
            printf '%s' "${pg_pass}" > "${BASE_DIR}/secrets/${env}/postgres_password"
            chmod 644 "${BASE_DIR}/secrets/${env}/postgres_password"
            break
        fi
        echo "  ⚠️  No puede estar vacía"
    done
    
    while true; do
        read -r -s -p "  odoo_admin_password: " odoo_pass
        echo ""
        if [ -n "${odoo_pass}" ]; then
            printf '%s' "${odoo_pass}" > "${BASE_DIR}/secrets/${env}/odoo_admin_password"
            chmod 644 "${BASE_DIR}/secrets/${env}/odoo_admin_password"
            break
        fi
        echo "  ⚠️  No puede estar vacía"
    done
    
    echo "  ✓ Configurados"
done

# ---------------------------------------------------------------------------
# Resumen
# ---------------------------------------------------------------------------
echo ""
echo "============================================"
echo "✓ Proyecto creado: ${BASE_DIR}"
echo ""
echo "Entornos disponibles:"
echo "  DEV:  ./start-dev.sh  → Odoo: http://localhost:8069 "
echo "  QA:   ./start-qa.sh   → Odoo: http://localhost:8070 "
echo "  PROD: ./start-prod.sh → Odoo: http://localhost:8071 "
echo ""
echo "NOTA: La primera vez cada entorno tardará"
echo "      1-2 minutos en inicializar su BD."
echo ""
echo "Ver estado de todos:"
echo "  ./status.sh"
echo "============================================"