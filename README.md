# Rbak

Gema Rails para respaldos eventuales o programados de:
- **Base de datos PostgreSQL** (`pg_dump -Fc`)
- **Active Storage (`storage/`)** (CDRs de SUNAT, imágenes, adjuntos)
- **Archivos extra** (`config/master.key`, `.env*`, certificados)
- **Manifiesto (`manifest.json`)** con checksums SHA-256

Con subida automática a **Google Drive**, cifrado AES-256 opcional y rotación (`keep_last`).

## Instalación

En tu `Gemfile` (usa carpeta local en desarrollo y GitHub en producción):

```ruby
if Dir.exist?("/mnt/SSD/Aplicaciones/gems/rbak")
    gem "rbak", path: "/mnt/SSD/Aplicaciones/gems/rbak"
else
    gem "rbak", git: "git@github.com:zarkiel/rbak.git", branch: "main"
end
```

## Configuración (`config/initializers/rbak.rb`)

```ruby
Rbak.configure do |config|
    config.app_name = "mi_app"
    config.include_database = true
    config.include_storage = true
    config.extra_paths = ["config/master.key", ".env.production"]

    config.auth_type = :oauth2 # o :service_account
    config.client_id = ENV["RBAK_CLIENT_ID"]
    config.client_secret = ENV["RBAK_CLIENT_SECRET"]
    config.refresh_token = ENV["RBAK_REFRESH_TOKEN"]
    config.drive_folder_id = ENV["RBAK_DRIVE_FOLDER_ID"]

    config.keep_last = 10
    # config.encryption_password = ENV["RBAK_ENCRYPTION_PASSWORD"] # Opcional (AES-256)
end
```

## Uso

- **Manual / eventual**:
  ```bash
  bundle exec rails rbak:run
  bundle exec rails rbak:list
  ```
- **Obtener `refresh_token` OAuth2** (una sola vez):
  ```bash
  bundle exec rails rbak:auth
  ```
- **Desde Ruby / consola**:
  ```ruby
  result = Rbak.run
  ```
- **Programado (`config/recurring.yml` con SolidQueue)**:
  ```yaml
  production:
    rbak_backup:
      class: Rbak::BackupJob
      queue: default
      schedule: every week at 3am
  ```

## Restauración

1. (Si fue cifrado) Descifrar:
   ```bash
   openssl enc -d -aes-256-cbc -pbkdf2 -in backup.tar.gz.enc -out backup.tar.gz
   ```
2. Descomprimir:
   ```bash
   tar -xzf backup.tar.gz
   ```
3. Restaurar DB PostgreSQL:
   ```bash
   pg_restore --clean --if-exists --no-owner --no-acl -d NOMBRE_DB database.dump
   ```
4. Restaurar Active Storage:
   ```bash
   tar -xzf storage.tar.gz -C /ruta/al/proyecto/
   ```
