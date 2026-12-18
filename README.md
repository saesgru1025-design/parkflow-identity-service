# ParkFlow Identity Service

Microservicio independiente de identidad, autenticación y gestión de usuarios/roles para el ecosistema **ParkFlow**. Emite tokens JWT firmados con **RS256** y expone el endpoint estándar JWKS para que los demás microservicios (`parkflow-parking-service` y `parkflow-billing-service`) validen los tokens de forma desacoplada y sin estado.

---

## Stack tecnológico

- **Java 21**
- **Spring Boot 3.5.14** (`Web`, `Security`, `OAuth2 Resource Server`, `Data JPA`, `Validation`, `Actuator`)
- **PostgreSQL** (`db_identity`) + **Flyway** (`flyway-core`, `flyway-database-postgresql`)
- **Maven** con Maven Wrapper (`./mvnw` / `mvnw.cmd`)
- **Docker** y **Docker Compose** para ejecución autónoma

---

## Estructura del repositorio

```text
parkflow-identity-service/
├── Dockerfile
├── docker-compose.yml
├── .env.example
├── pom.xml
├── infra/
│   └── init-db.sql
├── scripts/
│   └── New-JwtKeys.ps1
└── src/
    ├── main/
    │   ├── java/com/parkflow/identity/
    │   └── resources/
    │       ├── application.properties
    │       ├── application-docker.yml
    │       ├── application-migrate.properties
    │       └── db/migration/
    │           ├── V1__identity_schema.sql
    │           ├── V2__identity_invariants.sql
    │           └── V3__identity_permissions_and_seed.sql
    └── test/
```

---

## Migraciones y base de datos

Las migraciones Flyway se encuentran autocontenidas en `src/main/resources/db/migration/`:

- `V1__identity_schema.sql`: esquema inicial de usuarios y roles en `db_identity`.
- `V2__identity_invariants.sql`: restricciones e invariantes de integridad en base de datos.
- `V3__identity_permissions_and_seed.sql`: permisos de aplicación (`identity_app`) y datos semilla iniciales.

El arranque estándar en Hibernate usa `ddl-auto=validate`, por lo que la base de datos debe contar con el esquema aplicado (automático al usar el perfil `docker` con `IDENTITY_FLYWAY_ENABLED=true`).

---

## Endpoints principales

### Públicos (`permitAll`)

| Método | Ruta | Descripción |
| --- | --- | --- |
| `POST` | `/api/auth/register` | Registro inicial de usuario |
| `POST` | `/api/auth/login` | Autenticación con credenciales (BCrypt costo 12) y emisión de JWT RS256 |
| `GET` | `/.well-known/jwks.json` | Exposición de la clave pública RSA en formato JWK Set |
| `GET` | `/actuator/health` | Estado de salud del servicio (`liveness`/`readiness`) |
| `GET` | `/actuator/health/**` | Probes detallados de Actuator |

### Autenticados

| Método | Ruta | Descripción |
| --- | --- | --- |
| `GET` | `/api/auth/me` | Perfil y roles del usuario autenticado |

### Administración (`ROLE_ADMINISTRADOR`)

| Método | Ruta | Descripción |
| --- | --- | --- |
| `GET` | `/api/roles` | Listado de roles disponibles |
| `POST` | `/api/users` | Creación de usuario |
| `GET` | `/api/users` | Listado de usuarios |
| `GET` | `/api/users/{id}` | Consulta de usuario por ID |
| `PUT` | `/api/users/{id}` | Actualización de datos de usuario |
| `PATCH` | `/api/users/{id}/status` | Activación o suspensión de usuario |
| `PUT` | `/api/users/{id}/roles` | Asignación de roles a un usuario |

> Todas las demás rutas quedan denegadas por defecto (`anyRequest().denyAll()`).

---

## Variables de entorno

Puedes copiar `.env.example` a `.env` antes de levantar el contenedor. Nunca subas `.env` ni llaves privadas (`.pem`, `.key`, `.der`) al repositorio.

| Variable | Valor por defecto (`application.properties`) | Descripción |
| --- | --- | --- |
| `PORT` | `8081` | Puerto HTTP del servicio |
| `IDENTITY_PG_PORT` | `55431` (en `docker-compose.yml`) | Puerto host expuesto para PostgreSQL |
| `IDENTITY_DB_HOST` | `localhost` | Host de PostgreSQL |
| `IDENTITY_DB_PORT` | `5432` | Puerto de PostgreSQL |
| `IDENTITY_DB_NAME` | `db_identity` | Nombre de la base de datos |
| `IDENTITY_DB_USERNAME` | `identity_app` | Usuario de runtime para la aplicación |
| `IDENTITY_DB_PASSWORD` | `identity_app_dev_only` | Contraseña del usuario de runtime |
| `IDENTITY_FLYWAY_ENABLED` | `false` (`true` en perfil `docker`) | Habilita ejecución de Flyway al iniciar |
| `IDENTITY_DB_MIGRATION_USERNAME` | - | Usuario propietario/migrador de Flyway |
| `IDENTITY_DB_MIGRATION_PASSWORD` | - | Contraseña del usuario migrador |
| `IDENTITY_JWT_ISSUER` | `https://identity.parkflow.local` | Emisor (`iss`) de los tokens JWT |
| `IDENTITY_JWT_AUDIENCE` | `parkflow-api` | Audiencia (`aud`) esperada por los servicios |
| `IDENTITY_JWT_KEY_ID` | `parkflow-2026-01` | Identificador `kid` en JWKS |
| `IDENTITY_JWT_TTL` | `PT8H` | Duración del token JWT |
| `IDENTITY_JWT_PRIVATE_KEY_B64` | - | Clave privada PKCS#8 DER codificada en Base64 |
| `IDENTITY_JWT_PUBLIC_KEY_B64` | - | Clave pública X.509 SPKI DER codificada en Base64 |
| `PARKFLOW_CORS_ALLOWED_ORIGINS` | `http://localhost:5173,http://127.0.0.1:5173` | Orígenes CORS permitidos |

---

## Ejecución con Docker (modo independiente)

1. Generar el archivo `.env` (copiando `.env.example` automáticamente si no existe) con un par de llaves RSA-3072 nuevo (PowerShell):

```powershell
.\scripts\New-JwtKeys.ps1
```

2. Construir y levantar PostgreSQL + `parkflow-identity-service`:

```powershell
docker compose up -d --build
```

3. Verificar el estado y el endpoint JWKS:

```powershell
Invoke-RestMethod http://localhost:8081/actuator/health
Invoke-RestMethod http://localhost:8081/.well-known/jwks.json
```

Para detener los contenedores:

```powershell
docker compose down
```

---

## Ejecución de pruebas con Maven

### Localmente (Windows PowerShell)

```powershell
.\mvnw.cmd test
```

### En Linux / macOS

```bash
./mvnw test
```

### En contenedor Maven (Java 21)

```powershell
docker run --rm -v "${PWD}:/app" -w /app maven:3.9-eclipse-temurin-21 mvn -B test
```

> Nota: si ejecutas Maven dentro de un contenedor sin acceso al socket de Docker, las pruebas de integración basadas en Testcontainers se omiten automáticamente manteniendo el `BUILD SUCCESS` para las pruebas unitarias y de contexto.
