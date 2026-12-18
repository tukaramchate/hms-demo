# HMS Backend — Step-by-Step Local Runbook

This runbook covers the backend microservices in this repository. It is based on their Maven POMs and Spring configuration files; additional runtime integrations may be required by application code.

## Step 1 — Install and verify prerequisites

1. Install JDK 17 or newer and make sure `JAVA_HOME` is configured.
2. Open PowerShell at the repository root (`hms-backend`) and verify Java is available:

   ```powershell
   java -version
   ```

3. Maven does not need to be installed separately: every service has its own Windows Maven Wrapper, `mvnw.cmd`. The first build may need internet access to download Maven and dependencies.
4. Install and start PostgreSQL. The current service configuration expects it at `localhost:5432`.
5. Ensure the service ports in the table below are free.

## Step 2 — Create the PostgreSQL role and databases

The five database services use the database names below and share the environment variable names `DB_USERNAME` and `DB_PASSWORD`.

1. Connect as a PostgreSQL administrator to the default `postgres` database, using pgAdmin's Query Tool or `psql`. Example from PowerShell, if `psql` is on `PATH`:

   ```powershell
   psql -h localhost -p 5432 -U postgres -d postgres
   ```

2. For a fresh local setup, create an application role and databases owned by that role. Replace the password placeholder with a local password; use the same value later for `DB_PASSWORD`. If you already have a suitable database role, skip role creation and use that role instead.

   ```sql
   CREATE ROLE hms_app WITH LOGIN PASSWORD 'replace-with-a-local-password';
   CREATE DATABASE hms_user_db OWNER hms_app;
   CREATE DATABASE hms_profile_db OWNER hms_app;
   CREATE DATABASE hms_appointment_db OWNER hms_app;
   CREATE DATABASE hms_pharmacy_db OWNER hms_app;
   CREATE DATABASE hms_health_package_db OWNER hms_app;
   ```

   Run `CREATE DATABASE` statements outside a transaction. In `psql`, you can exit the prompt with `\q`.

3. Confirm that the databases exist by running:

   ```sql
   SELECT datname
   FROM pg_database
   WHERE datistemplate = false
   ORDER BY datname;
   ```

4. The JDBC URL pattern is `jdbc:postgresql://localhost:5432/<database_name>`. The modules currently use these URLs:

   | Service | Database | JDBC URL |
   |---|---|---|
   | UserMs | `hms_user_db` | `jdbc:postgresql://localhost:5432/hms_user_db` |
   | ProfileMS | `hms_profile_db` | `jdbc:postgresql://localhost:5432/hms_profile_db` |
   | AppointmentMS | `hms_appointment_db` | `jdbc:postgresql://localhost:5432/hms_appointment_db` |
   | PharmacyMS | `hms_pharmacy_db` | `jdbc:postgresql://localhost:5432/hms_pharmacy_db` |
   | HealthPackageMS | `hms_health_package_db` | `jdbc:postgresql://localhost:5432/hms_health_package_db` |

5. Test a connection as the application role. For example:

   ```powershell
   psql -h localhost -p 5432 -U hms_app -d hms_user_db
   ```

   At the `psql` prompt, run `SELECT current_database(), current_user, inet_server_addr(), inet_server_port();` and `SELECT 1;`. Repeat with the other database names if needed. If using a different role, substitute it for `hms_app`.

The services configure Hibernate with `ddl-auto=update`; after the database exists and the credentials have access, Hibernate can create/update application tables on service startup. The SQL above creates databases, not application tables.

## Step 3 — Configure the local `.env` file

The tracked root `.env.example` is a sanitized template. For a fresh checkout, copy it once with `Copy-Item .env.example .env`, then edit `.env` and replace every `CHANGE_ME` value. If `.env` already exists, do not overwrite it. The `.env` file is excluded by the root `.gitignore`; keep real passwords, tokens, and API keys there and never commit them. Spring Boot does not load a plain `.env` file automatically: use `run-service.ps1` below, which reads `.env`, checks the selected service's required keys, and starts that module with those environment variables.

| Environment variable | Used by | Required value |
|---|---|---|
| `DB_USERNAME` | UserMs, ProfileMS, AppointmentMS, PharmacyMS, HealthPackageMS | PostgreSQL role, e.g. `hms_app` |
| `DB_PASSWORD` | UserMs, ProfileMS, AppointmentMS, PharmacyMS, HealthPackageMS | Password for that PostgreSQL role |
| `JWT_SECRET` | GatewayMS, UserMs, ProfileMS, HealthPackageMS | Same strong secret in all these services; use a random secret appropriate for your JWT configuration |
| `MAIL_USERNAME`, `MAIL_PASSWORD` | UserMs | Gmail SMTP account and app password (when 2-step verification is enabled) |
| `S3_BUCKET_NAME`, `S3_REGION`, `AWS_ACCESS_KEY`, `AWS_SECRET_KEY` | AppointmentMS | AWS S3 bucket, region, and credentials |
| `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN` | AppointmentMS | Twilio credentials; the configured WhatsApp sender is the Twilio sandbox number |
| `GEMINI_API_KEY`, `GROQ_API_KEY`, `OPENROUTER_API_KEY` | AI-Service | AI provider API keys referenced by its properties |
| `QDRANT_HOST`, `QDRANT_API_KEY` | AI-Service | Qdrant endpoint and API key |

AI-Service has defaults for `QDRANT_PORT` (`6334`) and `QDRANT_COLLECTION` (`pulsecare-prescriptions`). Set those only if your Qdrant deployment uses different values. The listed AI provider keys have no defaults in its properties; provide them when launching AI-Service.

The starter `.env` has blank secret values. Replace the blanks and any example values such as `hms_app` with your own local configuration. Lines use simple `KEY=value` syntax; blank lines and lines beginning with `#` are ignored. Values may be wrapped in single or double quotes. Do not put PowerShell expressions in `.env`.

## Step 4 — Start the services in order

Run every service in its **own** VS Code terminal and keep the terminal open while the service runs. Start at the repository root for each command below. The launcher loads the root `.env` for each service, so no manual `$env:` assignments are needed. Fill the required keys in `.env` before starting each service.

If PowerShell blocks the script due to the current execution policy, allow scripts for only the current terminal session with `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass`, then continue. This does not change the machine-wide policy.

### 4.1 Start Eureka first

Eureka does not need database credentials. In terminal 1, from the repository root:

```powershell
.\run-service.ps1 -Module Eureka-server
```

Wait for the Eureka server to report that it has started before continuing. Client services currently point to `http://localhost:8761/eureka`.

### 4.2 Start UserMs

In a new terminal, from the repository root, run:

```powershell
.\run-service.ps1 -Module UserMs
```

### 4.3 Start ProfileMS

In a new terminal, from the repository root, run:

```powershell
.\run-service.ps1 -Module ProfileMS
```

### 4.4 Start AppointmentMS

In a new terminal, from the repository root, run:

```powershell
.\run-service.ps1 -Module AppointmentMS
```

### 4.5 Start PharmacyMS

In a new terminal, from the repository root, run:

```powershell
.\run-service.ps1 -Module PharmacyMS
```

### 4.6 Start HealthPackageMS

In a new terminal, from the repository root, run:

```powershell
.\run-service.ps1 -Module HealthPackageMS
```

### 4.7 Start AI-Service, if needed

In a new terminal, from the repository root, run:

```powershell
.\run-service.ps1 -Module AI-Service
```

### 4.8 Start GatewayMS last

In a new terminal, from the repository root, run:

```powershell
.\run-service.ps1 -Module GatewayMS
```

The configured ports are:

| Service | Port |
|---|---:|
| Eureka-server | 8761 |
| GatewayMS | 9000 |
| UserMs | 8080 |
| ProfileMS | 9100 |
| AppointmentMS | 9200 |
| PharmacyMS | 9300 |
| AI-Service | 9500 |
| HealthPackageMS | 9800 |

## Step 5 — Verify startup

1. Open `http://localhost:8761` and check that Eureka is available and the started client services register.
2. Check each service terminal for a successful Spring Boot startup message and absence of errors such as unresolved placeholders, PostgreSQL connection failures, or port conflicts.
3. If a database service fails to connect, verify PostgreSQL is running, its database exists, the matching values in `.env` are correct, and the configured role has access to that database.
4. If the launcher reports missing keys or a service reports an unresolved placeholder, fill the named key in `.env` and rerun that service's launcher.
5. Gateway routes use Eureka service discovery. Start the corresponding backend service before expecting its route to work.

## Optional configuration notes

- Database URLs and Eureka URLs are currently hard-coded to localhost. For container or remote deployments, externalize the database host/port and configure each client with the correct Eureka address.
- `spring.datasource.driver-class-name=org.postgresql.Driver` is optional because Spring Boot should infer the driver from the JDBC URL and PostgreSQL runtime dependency.
- `spring.jpa.hibernate.ddl-auto=update` and `spring.jpa.show-sql=true` are development-oriented settings; review them before production use.
- The modules are separate Maven projects with different Spring Boot/Spring Cloud release versions. Build and launch each from its own module directory; there is no root Maven POM in this workspace.
- AWS Secrets Manager/STS dependencies appear in several POMs, but the reviewed properties alone do not identify all runtime secrets those services may use. Additional requirements may depend on application code.

This runbook covers the backend services only; it does not start a separate frontend application.
