# frozen_string_literal: true

require "digest"
require "fileutils"
require "json"
require "open3"
require "securerandom"

module Rbak
    class BackupRunner
        DATABASE_DUMPERS = {
            postgresql: { dumper: Dumpers::PostgresDumper, filename: "database.dump" },
            mysql: { dumper: Dumpers::MysqlDumper, filename: "database.sql" }
        }.freeze

        def initialize(config)
            @config = config
            @logger = config.resolved_logger
        end

        def run
            started_at = Time.now
            @config.validate!

            timestamp = started_at.strftime("%Y-%m-%d_%H%M%S")
            env_name = defined?(Rails) ? Rails.env : (ENV["RAILS_ENV"] || "development")
            base_name = "#{@config.resolved_app_name}_#{env_name}_#{timestamp}"

            work_dir = @config.resolved_temp_dir.join("#{base_name}_#{SecureRandom.hex(4)}")
            payload_dir = work_dir.join(base_name)
            FileUtils.mkdir_p(payload_dir)

            artifacts = []

            if @config.include_database
                db_file = dump_database(payload_dir)
                artifacts << artifact_metadata(db_file)
            end

            archive_dumper = Dumpers::ArchiveDumper.new(logger: @logger)

            if @config.include_storage
                storage_file = payload_dir.join("storage.tar.gz")
                if archive_dumper.dump_storage(@config.resolved_storage_path, storage_file)
                    artifacts << artifact_metadata(storage_file)
                end
            end

            if @config.extra_paths && !@config.extra_paths.empty?
                root_dir = defined?(Rails) && Rails.root ? Rails.root : Pathname.pwd
                extras_file = payload_dir.join("extra_files.tar.gz")
                if archive_dumper.dump_extra_paths(@config.extra_paths, root_dir, extras_file)
                    artifacts << artifact_metadata(extras_file)
                end
            end

            raise DumpError, "No backup artifacts were generated" if artifacts.empty?

            manifest = {
                app_name: @config.resolved_app_name,
                environment: env_name,
                created_at: started_at.iso8601,
                ruby_version: RUBY_VERSION,
                rails_version: defined?(Rails) ? Rails.version : nil,
                artifacts: artifacts
            }
            File.write(payload_dir.join("manifest.json"), JSON.pretty_generate(manifest))

            archive_path = work_dir.join("#{base_name}.tar.gz")
            _stdout, stderr, status = Open3.capture3("tar", "-czf", archive_path.to_s, "-C", work_dir.to_s, base_name)
            unless status.success?
                raise DumpError, "Failed to create final archive (exit #{status.exitstatus}): #{stderr.strip}"
            end

            encrypted = false
            upload_path = archive_path
            if @config.encryption_password && !@config.encryption_password.to_s.empty?
                encrypted_path = work_dir.join("#{base_name}.tar.gz.enc")
                encrypt_file(archive_path, encrypted_path, @config.encryption_password.to_s)
                upload_path = encrypted_path
                encrypted = true
            end

            uploader = Storage.build(@config, logger: @logger)
            uploaded = uploader.upload(upload_path)
            uploader.prune!(prefix: "#{@config.resolved_app_name}_#{env_name}_", keep_last: @config.keep_last)

            duration = (Time.now - started_at).round(2)
            @logger.info("[Rbak] Backup completed in #{duration}s: #{uploaded.name} (ID: #{uploaded.id})")

            Result.new(
                success: true,
                file_name: uploaded.name,
                drive_file_id: uploaded.id,
                size_bytes: File.size(upload_path),
                duration_seconds: duration,
                encrypted: encrypted
            )
        rescue => e
            @logger.error("[Rbak] Backup failed: #{e.class} - #{e.message}")
            Result.new(
                success: false,
                error_message: e.message
            )
        ensure
            FileUtils.rm_rf(work_dir) if work_dir && File.exist?(work_dir)
        end

        private

        def dump_database(payload_dir)
            adapter = Dumpers::DatabaseDumper.detect_adapter(@config.database_adapter)
            entry = DATABASE_DUMPERS.fetch(adapter) do
                raise ConfigurationError, "Unsupported database_adapter: #{adapter}"
            end

            db_file = payload_dir.join(entry[:filename])
            entry[:dumper].new(logger: @logger).dump(db_file)
            db_file
        end

        def artifact_metadata(path)
            {
                file: path.basename.to_s,
                size_bytes: File.size(path),
                sha256: Digest::SHA256.file(path).hexdigest
            }
        end

        def encrypt_file(input_path, output_path, password)
            @logger.info("[Rbak] Encrypting backup archive with AES-256-CBC...")
            env = { "RBAK_ENC_PASS" => password }
            _stdout, stderr, status = Open3.capture3(
                env,
                "openssl", "enc", "-aes-256-cbc", "-pbkdf2", "-salt",
                "-in", input_path.to_s,
                "-out", output_path.to_s,
                "-pass", "env:RBAK_ENC_PASS"
            )
            unless status.success?
                raise DumpError, "Failed to encrypt backup (exit #{status.exitstatus}): #{stderr.strip}"
            end
        end
    end
end
