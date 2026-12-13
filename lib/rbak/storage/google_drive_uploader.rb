# frozen_string_literal: true

require "google/apis/drive_v3"
require "googleauth"
require "net/http"
require "uri"
require "json"

module Rbak
    module Storage
        class GoogleDriveUploader < Base
            DRIVE_SCOPE = Google::Apis::DriveV3::AUTH_DRIVE_FILE
            FULL_DRIVE_SCOPE = Google::Apis::DriveV3::AUTH_DRIVE

            def validate!
                raise ConfigurationError, "drive_folder_id es obligatorio" if drive_folder_id.to_s.strip.empty?

                case auth_type.to_sym
                when :oauth2
                    missing = []
                    missing << "client_id" if client_id.to_s.strip.empty?
                    missing << "client_secret" if client_secret.to_s.strip.empty?
                    missing << "refresh_token" if refresh_token.to_s.strip.empty?
                    unless missing.empty?
                        raise ConfigurationError, "Faltan credenciales OAuth2: #{missing.join(', ')}"
                    end
                when :service_account
                    if service_account_json_path.to_s.strip.empty? || !File.exist?(service_account_json_path.to_s)
                        raise ConfigurationError, "service_account_json_path no existe o no fue configurado"
                    end
                else
                    raise ConfigurationError, "auth_type inválido: #{auth_type} (use :oauth2 o :service_account)"
                end
            end

            def upload(file_path)
                path = Pathname.new(file_path)
                raise UploadError, "Archivo no encontrado: #{path}" unless path.exist?

                metadata = Google::Apis::DriveV3::File.new(
                    name: path.basename.to_s,
                    parents: [drive_folder_id]
                )

                @logger.info("[Rbak] Subiendo '#{path.basename}' (#{(File.size(path) / 1024.0 / 1024.0).round(2)} MB) a Google Drive...")

                file = drive_service.create_file(
                    metadata,
                    upload_source: path.to_s,
                    content_type: "application/octet-stream",
                    fields: "id, name, size, createdTime",
                    supports_all_drives: true
                )

                UploadedFile.new(
                    id: file.id,
                    name: file.name,
                    size: file.size,
                    created_time: file.created_time
                )
            rescue Google::Apis::Error => e
                raise UploadError, "Error de Google Drive al subir archivo: #{e.message}"
            end

            def list(prefix: nil, page_size: 100)
                q_parts = [
                    "'#{drive_folder_id}' in parents",
                    "trashed = false"
                ]
                q_parts << "name contains '#{prefix.gsub("'", "\\\\'")}'" if prefix && !prefix.empty?

                response = drive_service.list_files(
                    q: q_parts.join(" and "),
                    order_by: "createdTime desc",
                    page_size: page_size,
                    fields: "files(id, name, size, createdTime)",
                    supports_all_drives: true,
                    include_items_from_all_drives: true
                )

                (response.files || []).map do |f|
                    UploadedFile.new(
                        id: f.id,
                        name: f.name,
                        size: f.size,
                        created_time: f.created_time
                    )
                end
            rescue Google::Apis::Error => e
                raise UploadError, "Error de Google Drive al listar backups: #{e.message}"
            end

            def prune!(prefix:, keep_last:)
                limit = keep_last.to_i
                return 0 if limit <= 0

                files = list(prefix: prefix)
                return 0 if files.length <= limit

                to_delete = files.drop(limit)
                deleted = 0

                to_delete.each do |file|
                    drive_service.delete_file(file.id, supports_all_drives: true)
                    @logger.info("[Rbak] Backup antiguo eliminado de Drive: #{file.name} (#{file.id})")
                    deleted += 1
                rescue Google::Apis::Error => e
                    @logger.warn("[Rbak] No se pudo eliminar '#{file.name}': #{e.message}")
                end

                deleted
            end

            def self.authorize_url(client_id:, redirect_uri: "http://localhost")
                params = URI.encode_www_form(
                    client_id: client_id,
                    redirect_uri: redirect_uri,
                    response_type: "code",
                    scope: FULL_DRIVE_SCOPE,
                    access_type: "offline",
                    prompt: "consent"
                )
                "https://accounts.google.com/o/oauth2/v2/auth?#{params}"
            end

            def self.exchange_code(client_id:, client_secret:, code:, redirect_uri: "http://localhost")
                uri = URI("https://oauth2.googleapis.com/token")
                res = Net::HTTP.post_form(
                    uri,
                    client_id: client_id,
                    client_secret: client_secret,
                    code: code,
                    redirect_uri: redirect_uri,
                    grant_type: "authorization_code"
                )
                data = JSON.parse(res.body)
                unless res.is_a?(Net::HTTPSuccess) && data["refresh_token"]
                    raise UploadError, "No se pudo obtener refresh_token: #{res.body}"
                end

                data
            end

            private

            def option(key, default = nil)
                opts = @config.storage_options || {}
                val = opts.key?(key) ? opts[key] : opts[key.to_s]
                return val unless val.nil?

                @config.respond_to?(key) ? @config.public_send(key) : default
            end

            def drive_folder_id
                option(:drive_folder_id)
            end

            def auth_type
                option(:auth_type, :oauth2)
            end

            def client_id
                option(:client_id)
            end

            def client_secret
                option(:client_secret)
            end

            def refresh_token
                option(:refresh_token)
            end

            def service_account_json_path
                option(:service_account_json_path)
            end

            def drive_service
                @drive_service ||= begin
                    service = Google::Apis::DriveV3::DriveService.new
                    service.client_options.application_name = "Rbak"
                    service.authorization = build_authorization
                    service
                end
            end

            def build_authorization
                case auth_type.to_sym
                when :oauth2
                    creds = Google::Auth::UserRefreshCredentials.new(
                        client_id: client_id,
                        client_secret: client_secret,
                        refresh_token: refresh_token,
                        scope: FULL_DRIVE_SCOPE
                    )
                    creds.fetch_access_token!
                    creds
                when :service_account
                    creds = File.open(service_account_json_path.to_s) do |io|
                        Google::Auth::ServiceAccountCredentials.make_creds(
                            json_key_io: io,
                            scope: FULL_DRIVE_SCOPE
                        )
                    end
                    creds.fetch_access_token!
                    creds
                end
            end
        end
    end
end
