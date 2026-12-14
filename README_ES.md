# Rbak

*[Leer en inglés / Read in English](README.md)*

Gema para Ruby on Rails diseñada para generar respaldos eventuales o programados de forma sencilla y confiable, empaquetándolos con verificación de integridad, cifrado opcional y subida automática a Google Drive con rotación de versiones.

## Características

- **Bases de datos PostgreSQL y MySQL**: detecta automáticamente el adaptador activo de `ActiveRecord` (`postgresql`/`postgis` con `pg_dump -Fc --no-owner --no-acl`, o `mysql2`/`trilogy` con `mysqldump --single-transaction`).
- **Active Storage**: empaqueta el directorio `storage/` en `storage.tar.gz` (omitiéndolo limpiamente si no existe o está vacío).
- **Archivos adicionales (`extra_paths`)**: respalda archivos y directorios sensibles o de configuración (por ejemplo, `config/master.key`, `.env.production`, certificados) en `extra_files.tar.gz`.
- **Manifiesto de integridad (`manifest.json`)**: incluye metadatos del entorno (`app_name`, `environment`, `created_at`, `ruby_version`, `rails_version`) y el tamaño y hash `SHA-256` de cada artefacto generado.
- **Cifrado opcional AES-256-CBC**: protege el paquete final con `openssl` usando PBKDF2 y salt (`*.tar.gz.enc`).
- **Subida a Google Drive**: soporta autenticación vía **OAuth2** o **Service Account**, incluyendo unidades compartidas (*Shared Drives*).
- **Rotación automática (`keep_last`)**: conserva únicamente los últimos `N` respaldos por aplicación y entorno, eliminando los más antiguos.
- **Integración con Rails**: incluye `Railtie` con tareas Rake (`rbak:run`, `rbak:list`, `rbak:auth`) y un `ActiveJob` (`Rbak::BackupJob`) listo para programarse con Solid Queue u otros adaptadores.
- **Arquitectura extensible**: permite registrar proveedores de almacenamiento personalizados mediante `Rbak::Storage.register`.

## Requisitos

- **Ruby**: `>= 3.0.0`
- **Rails**: `railties >= 6.0`, `activejob >= 6.0`
- **Herramientas del sistema**:
  - `tar`
  - `pg_dump` (requerido si `include_database = true` con PostgreSQL)
  - `mysqldump` (requerido si `include_database = true` con MySQL)
  - `openssl` (requerido si se configura `encryption_password`)

## Instalación

Agrega la gema a tu `Gemfile`:

```ruby
gem "rbak"
```

Y ejecuta:

```bash
bundle install
```

O instálala directamente desde RubyGems:

```bash
gem install rbak
```

## Configuración

Crea un initializer en `config/initializers/rbak.rb`:

### Ejemplo con OAuth2 (recomendado para cuentas personales de Google Drive)

```ruby
Rbak.configure do |config|
    config.app_name = "mi_app"
    config.include_database = true
    config.include_storage = true
    config.extra_paths = ["config/master.key", ".env.production"]

    config.storage_provider = :google_drive
    config.auth_type = :oauth2
    config.client_id = ENV["RBAK_CLIENT_ID"]
    config.client_secret = ENV["RBAK_CLIENT_SECRET"]
    config.refresh_token = ENV["RBAK_REFRESH_TOKEN"]
    config.drive_folder_id = ENV["RBAK_DRIVE_FOLDER_ID"]

    config.keep_last = 10
    # Opcional: cifra el paquete final con AES-256-CBC
    # config.encryption_password = ENV["RBAK_ENCRYPTION_PASSWORD"]
end
```

### Ejemplo con Service Account

```ruby
Rbak.configure do |config|
    config.app_name = "mi_app"
    config.auth_type = :service_account
    config.service_account_json_path = Rails.root.join("config/google_service_account.json").to_s
    config.drive_folder_id = ENV["RBAK_DRIVE_FOLDER_ID"]
    config.keep_last = 10
end
```

> **Nota**: Si utilizas una Service Account, asegúrate de compartir la carpeta destino en Google Drive (o la Unidad Compartida) con el correo electrónico de la Service Account con permisos de **Editor**.

### Opciones de configuración

| Opción | Valor por defecto | Descripción |
| --- | --- | --- |
| `app_name` | Nombre de `Rails.application` (o `"rails_app"`) | Prefijo utilizado para nombrar y rotar los archivos de respaldo. |
| `include_database` | `true` | Si es `true`, genera el dump de la base de datos configurada en ActiveRecord (`pg_dump` o `mysqldump`). |
| `database_adapter` | `nil` (autodetección) | Sobrescritura opcional (`:postgresql` o `:mysql`). Se autodetecta desde ActiveRecord por defecto. |
| `include_storage` | `true` | Si es `true`, empaqueta el directorio de Active Storage. |
| `storage_path` | `Rails.root.join("storage")` | Ruta del directorio de archivos de Active Storage. |
| `extra_paths` | `["config/master.key"]` | Lista de rutas (relativas a `Rails.root` o absolutas) a incluir en `extra_files.tar.gz`. |
| `temp_dir` | `Rails.root.join("tmp", "rbak")` | Directorio temporal donde se arman los paquetes (se limpia automáticamente al finalizar). |
| `encryption_password` | `nil` | Contraseña para cifrar el `.tar.gz` resultante con AES-256-CBC (`PBKDF2`). |
| `storage_provider` | `:google_drive` | Proveedor de almacenamiento registrado o clase que herede de `Rbak::Storage::Base`. |
| `storage_options` | `{}` | Hash opcional de opciones específicas del proveedor (tiene prioridad sobre los atributos directos). |
| `auth_type` | `:oauth2` | Método de autenticación para Google Drive (`:oauth2` o `:service_account`). |
| `client_id` | `nil` | Client ID de Google OAuth2. |
| `client_secret` | `nil` | Client Secret de Google OAuth2. |
| `refresh_token` | `nil` | Refresh Token de Google OAuth2. |
| `service_account_json_path` | `nil` | Ruta al archivo JSON de credenciales de Service Account. |
| `drive_folder_id` | `nil` | ID de la carpeta en Google Drive donde se subirán los respaldos (obligatorio). |
| `keep_last` | `10` | Cantidad de respaldos recientes a conservar por aplicación y entorno. Valores `<= 0` desactivan la rotación. |
| `logger` | `Rails.logger` (o `$stdout`) | Logger utilizado para registrar el progreso y errores. |

## Autenticación OAuth2 (una sola vez)

Si utilizas `:oauth2`, puedes obtener tu `refresh_token` mediante el asistente interactivo incluido:

```bash
bundle exec rails rbak:auth
```

El asistente te pedirá el `Client ID` y `Client Secret`, generará la URL de autorización de Google y, tras pegar el parámetro `code` de la redirección (`http://localhost/?code=...`), imprimirá el `refresh_token` para guardarlo en tus variables de entorno o credenciales.

## Uso

### Tareas Rake

- **Ejecutar un respaldo manual**:
  ```bash
  bundle exec rails rbak:run
  ```
- **Listar respaldos almacenados en el proveedor**:
  ```bash
  bundle exec rails rbak:list
  ```
- **Obtener `refresh_token` OAuth2**:
  ```bash
  bundle exec rails rbak:auth
  ```

### Desde Ruby / Consola Rails

```ruby
result = Rbak.run

if result.success?
    puts "Archivo: #{result.file_name}"
    puts "Drive ID: #{result.drive_file_id}"
    puts "Tamaño: #{result.size_bytes} bytes"
    puts "Duración: #{result.duration_seconds}s"
    puts "Cifrado: #{result.encrypted}"
else
    warn "Error en respaldo: #{result.error_message}"
end
```

`Rbak.run` captura excepciones internas y devuelve siempre un `Rbak::Result` (`Struct` con `success?`, `file_name`, `drive_file_id`, `size_bytes`, `duration_seconds`, `encrypted`, `error_message`).

### Respaldos programados (ActiveJob / Solid Queue)

La gema incluye `Rbak::BackupJob` (hereda de `ActiveJob::Base` en la cola `default`), que lanza `Rbak::Error` si el respaldo falla para permitir reintentos del adaptador de colas.

Ejemplo con **Solid Queue** en `config/recurring.yml`:

```yaml
production:
  rbak_backup:
    class: Rbak::BackupJob
    queue: default
    schedule: every week at 3am
```

## Estructura del paquete de respaldo

Cada ejecución genera un archivo con el formato `<app_name>_<environment>_<YYYY-MM-DD_HHMMSS>.tar.gz` (o `.tar.gz.enc` si está cifrado), cuyo contenido es:

```text
<app_name>_<environment>_<YYYY-MM-DD_HHMMSS>/
├── database.dump          # Dump de PostgreSQL en formato custom (o database.sql para MySQL) si include_database = true
├── storage.tar.gz         # Directorio de Active Storage (si include_storage = true y no está vacío)
├── extra_files.tar.gz     # Archivos indicados en extra_paths (si existen)
└── manifest.json          # Metadatos y checksums SHA-256 de cada artefacto
```

Ejemplo de `manifest.json`:

```json
{
  "app_name": "mi_app",
  "environment": "production",
  "created_at": "2026-12-12T03:00:00-05:00",
  "ruby_version": "3.3.0",
  "rails_version": "8.0.0",
  "artifacts": [
    {
      "file": "database.dump",
      "size_bytes": 1048576,
      "sha256": "..."
    }
  ]
}
```

## Proveedores de almacenamiento personalizados

Puedes implementar y registrar tu propio backend de almacenamiento heredando de `Rbak::Storage::Base`:

```ruby
class MiCustomUploader < Rbak::Storage::Base
    def validate!
        # Validar credenciales o configuración requerida
    end

    def upload(file_path)
        # Subir archivo y retornar Rbak::Storage::UploadedFile.new(id:, name:, size:, created_time:)
    end

    def list(prefix: nil, page_size: 100)
        # Retornar arreglo de Rbak::Storage::UploadedFile ordenados del más reciente al más antiguo
    end

    def prune!(prefix:, keep_last:)
        # Eliminar archivos antiguos conservando keep_last y retornar cantidad eliminada
    end
end

Rbak::Storage.register(:mi_proveedor, MiCustomUploader)
```

Y configurarlo en `config/initializers/rbak.rb`:

```ruby
Rbak.configure do |config|
    config.storage_provider = :mi_proveedor
    config.storage_options = { bucket: "mis-respaldos" }
end
```

## Restauración

1. **Descifrar el paquete** (únicamente si se configuró `encryption_password`):
   ```bash
   openssl enc -d -aes-256-cbc -pbkdf2 -in mi_app_production_2026-12-12_030000.tar.gz.enc -out backup.tar.gz
   ```
2. **Descomprimir el paquete principal**:
   ```bash
   tar -xzf backup.tar.gz
   cd mi_app_production_2026-12-12_030000
   ```
3. **Verificar integridad** (opcional, comparando con `manifest.json`):
   ```bash
   sha256sum database.dump storage.tar.gz extra_files.tar.gz
   ```
4. **Restaurar la base de datos**:
   - **PostgreSQL**:
     ```bash
     pg_restore --clean --if-exists --no-owner --no-acl -d NOMBRE_DB database.dump
     ```
   - **MySQL**:
     ```bash
     mysql -u USUARIO_DB -p NOMBRE_DB < database.sql
     ```
5. **Restaurar Active Storage**:
   ```bash
   tar -xzf storage.tar.gz -C /ruta/al/proyecto/
   ```
6. **Restaurar archivos extra** (si aplica):
   ```bash
   tar -xzf extra_files.tar.gz -C /ruta/al/proyecto/
   ```
