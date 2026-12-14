# Rbak

*[Leer en español](README_ES.md)*

A Ruby on Rails gem designed for simple, reliable on-demand or scheduled backups, featuring integrity verification, optional encryption, and automatic upload to Google Drive with version rotation.

## Features

- **PostgreSQL & MySQL databases**: automatically detects the active `ActiveRecord` adapter (`postgresql`/`postgis` via `pg_dump -Fc --no-owner --no-acl`, or `mysql2`/`trilogy` via `mysqldump --single-transaction`).
- **Active Storage**: archives the `storage/` directory into `storage.tar.gz` (cleanly skipped if missing or empty).
- **Extra files (`extra_paths`)**: backs up sensitive or configuration files and directories (e.g., `config/master.key`, `.env.production`, certificates) into `extra_files.tar.gz`.
- **Integrity manifest (`manifest.json`)**: records environment metadata (`app_name`, `environment`, `created_at`, `ruby_version`, `rails_version`) along with byte size and `SHA-256` checksums for each generated artifact.
- **Optional AES-256-CBC encryption**: protects the final archive using `openssl` with PBKDF2 and salt (`*.tar.gz.enc`).
- **Google Drive upload**: supports both **OAuth2** and **Service Account** authentication, including Shared Drives.
- **Automatic rotation (`keep_last`)**: retains only the latest `N` backups per application and environment, deleting older ones.
- **Rails integration**: ships a `Railtie` with Rake tasks (`rbak:run`, `rbak:list`, `rbak:auth`) and an `ActiveJob` (`Rbak::BackupJob`) ready for scheduling with Solid Queue or other adapters.
- **Extensible storage architecture**: register custom storage providers via `Rbak::Storage.register`.

## Requirements

- **Ruby**: `>= 3.1.0`
- **Rails**: `railties >= 6.0`, `activejob >= 6.0`
- **System tools**:
  - `tar`
  - `pg_dump` (required when `include_database = true` with PostgreSQL)
  - `mysqldump` (required when `include_database = true` with MySQL)
  - `openssl` (required when `encryption_password` is set)

## Installation

Add the gem to your `Gemfile`:

```ruby
gem "rbak"
```

And run:

```bash
bundle install
```

Or install it directly from RubyGems:

```bash
gem install rbak
```

## Configuration

Create an initializer at `config/initializers/rbak.rb`:

### Example with OAuth2 (recommended for personal Google Drive accounts)

```ruby
Rbak.configure do |config|
    config.app_name = "my_app"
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
    # Optional: encrypt the final archive with AES-256-CBC
    # config.encryption_password = ENV["RBAK_ENCRYPTION_PASSWORD"]
end
```

### Example with Service Account

```ruby
Rbak.configure do |config|
    config.app_name = "my_app"
    config.auth_type = :service_account
    config.service_account_json_path = Rails.root.join("config/google_service_account.json").to_s
    config.drive_folder_id = ENV["RBAK_DRIVE_FOLDER_ID"]
    config.keep_last = 10
end
```

> **Note**: When using a Service Account, make sure to share the destination Google Drive folder (or Shared Drive) with the Service Account email with **Editor** permissions.

### Configuration options

| Option | Default | Description |
| --- | --- | --- |
| `app_name` | `Rails.application` name (or `"rails_app"`) | Prefix used for naming and rotating backup files. |
| `include_database` | `true` | When `true`, dumps the configured ActiveRecord database (`pg_dump` or `mysqldump`). |
| `database_adapter` | `nil` (auto-detected) | Optional override (`:postgresql` or `:mysql`). Auto-detected from ActiveRecord by default. |
| `include_storage` | `true` | When `true`, archives the Active Storage directory. |
| `storage_path` | `Rails.root.join("storage")` | Path to the Active Storage files directory. |
| `extra_paths` | `["config/master.key"]` | List of paths (relative to `Rails.root` or absolute) to include in `extra_files.tar.gz`. |
| `temp_dir` | `Rails.root.join("tmp", "rbak")` | Temporary working directory for assembling archives (automatically cleaned up afterwards). |
| `encryption_password` | `nil` | Password used to encrypt the resulting `.tar.gz` with AES-256-CBC (`PBKDF2`). |
| `storage_provider` | `:google_drive` | Registered storage provider symbol or a class inheriting from `Rbak::Storage::Base`. |
| `storage_options` | `{}` | Optional hash of provider-specific options (takes precedence over top-level config attributes). |
| `auth_type` | `:oauth2` | Authentication method for Google Drive (`:oauth2` or `:service_account`). |
| `client_id` | `nil` | Google OAuth2 Client ID. |
| `client_secret` | `nil` | Google OAuth2 Client Secret. |
| `refresh_token` | `nil` | Google OAuth2 Refresh Token. |
| `service_account_json_path` | `nil` | Path to the Service Account JSON credentials file. |
| `drive_folder_id` | `nil` | Target Google Drive folder ID where backups are uploaded (required). |
| `keep_last` | `10` | Number of recent backups to retain per app and environment. Values `<= 0` disable rotation. |
| `logger` | `Rails.logger` (or `$stdout`) | Logger used for progress and error output. |

## OAuth2 Authentication (one-time setup)

When using `:oauth2`, you can obtain your `refresh_token` with the built-in interactive wizard:

```bash
bundle exec rails rbak:auth
```

The wizard prompts for your `Client ID` and `Client Secret`, prints a Google authorization URL, and exchanges the `code` parameter from the redirect URL (`http://localhost/?code=...`) for a `refresh_token` that you can store in your environment variables or Rails credentials.

## Usage

### Rake Tasks

- **Run a manual backup**:
  ```bash
  bundle exec rails rbak:run
  ```
- **List backups stored in the configured provider**:
  ```bash
  bundle exec rails rbak:list
  ```
- **Obtain an OAuth2 `refresh_token`**:
  ```bash
  bundle exec rails rbak:auth
  ```

### From Ruby / Rails Console

```ruby
result = Rbak.run

if result.success?
    puts "File: #{result.file_name}"
    puts "Drive ID: #{result.drive_file_id}"
    puts "Size: #{result.size_bytes} bytes"
    puts "Duration: #{result.duration_seconds}s"
    puts "Encrypted: #{result.encrypted}"
else
    warn "Backup error: #{result.error_message}"
end
```

`Rbak.run` rescues internal exceptions and always returns an `Rbak::Result` (`Struct` with `success?`, `file_name`, `drive_file_id`, `size_bytes`, `duration_seconds`, `encrypted`, `error_message`).

### Scheduled Backups (ActiveJob / Solid Queue)

The gem includes `Rbak::BackupJob` (inheriting from `ActiveJob::Base` on the `default` queue), which raises `Rbak::Error` on failure so queue adapters can retry the job.

Example with **Solid Queue** in `config/recurring.yml`:

```yaml
production:
  rbak_backup:
    class: Rbak::BackupJob
    queue: default
    schedule: every week at 3am
```

## Backup Archive Structure

Each run produces an archive named `<app_name>_<environment>_<YYYY-MM-DD_HHMMSS>.tar.gz` (or `.tar.gz.enc` when encrypted) with the following contents:

```text
<app_name>_<environment>_<YYYY-MM-DD_HHMMSS>/
├── database.dump          # Custom-format PostgreSQL dump (or database.sql for MySQL) when include_database = true
├── storage.tar.gz         # Active Storage archive (when include_storage = true and non-empty)
├── extra_files.tar.gz     # Files listed in extra_paths (when present)
└── manifest.json          # Metadata and SHA-256 checksums for each artifact
```

Example `manifest.json`:

```json
{
  "app_name": "my_app",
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

## Custom Storage Providers

You can implement and register your own storage backend by subclassing `Rbak::Storage::Base`:

```ruby
class MyCustomUploader < Rbak::Storage::Base
    def validate!
        # Validate required credentials or configuration
    end

    def upload(file_path)
        # Upload file and return Rbak::Storage::UploadedFile.new(id:, name:, size:, created_time:)
    end

    def list(prefix: nil, page_size: 100)
        # Return an array of Rbak::Storage::UploadedFile sorted newest first
    end

    def prune!(prefix:, keep_last:)
        # Delete old backups keeping keep_last and return the number deleted
    end
end

Rbak::Storage.register(:my_provider, MyCustomUploader)
```

Then configure it in `config/initializers/rbak.rb`:

```ruby
Rbak.configure do |config|
    config.storage_provider = :my_provider
    config.storage_options = { bucket: "my-backups" }
end
```

## Restoration

1. **Decrypt the archive** (only if `encryption_password` was configured):
   ```bash
   openssl enc -d -aes-256-cbc -pbkdf2 -in my_app_production_2026-12-12_030000.tar.gz.enc -out backup.tar.gz
   ```
2. **Extract the main archive**:
   ```bash
   tar -xzf backup.tar.gz
   cd my_app_production_2026-12-12_030000
   ```
3. **Verify integrity** (optional, comparing against `manifest.json`):
   ```bash
   sha256sum database.dump storage.tar.gz extra_files.tar.gz
   ```
4. **Restore the database**:
   - **PostgreSQL**:
     ```bash
     pg_restore --clean --if-exists --no-owner --no-acl -d DB_NAME database.dump
     ```
   - **MySQL**:
     ```bash
     mysql -u DB_USER -p DB_NAME < database.sql
     ```
5. **Restore Active Storage**:
   ```bash
   tar -xzf storage.tar.gz -C /path/to/project/
   ```
6. **Restore extra files** (if applicable):
   ```bash
   tar -xzf extra_files.tar.gz -C /path/to/project/
   ```
