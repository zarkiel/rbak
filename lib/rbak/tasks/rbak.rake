# frozen_string_literal: true

namespace :rbak do
    desc "Ejecuta un backup completo (DB, storage, extra_paths) y lo sube a Google Drive"
    task run: :environment do
        result = Rbak.run
        if result.success?
            mb = (result.size_bytes.to_f / 1024.0 / 1024.0).round(2)
            puts "[Rbak] OK: #{result.file_name} (#{mb} MB) en #{result.duration_seconds}s | Drive ID: #{result.drive_file_id}"
        else
            warn "[Rbak] ERROR: #{result.error_message}"
            exit 1
        end
    end

    desc "Lista los backups almacenados en el proveedor configurado"
    task list: :environment do
        config = Rbak.configuration
        config.validate!
        uploader = Rbak::Storage.build(config)
        files = uploader.list(prefix: "#{config.resolved_app_name}_")

        if files.empty?
            puts "[Rbak] No hay backups en el proveedor #{config.storage_provider}."
        else
            files.each do |f|
                mb = (f.size.to_f / 1024.0 / 1024.0).round(2)
                puts "#{f.created_time} | #{f.name} | #{mb} MB | ID: #{f.id}"
            end
        end
    end

    desc "Asistente interactivo para obtener un refresh_token OAuth2 de Google Drive"
    task :auth do
        print "Client ID: "
        client_id = $stdin.gets&.strip
        print "Client Secret: "
        client_secret = $stdin.gets&.strip

        if client_id.to_s.empty? || client_secret.to_s.empty?
            warn "Client ID y Client Secret son obligatorios."
            exit 1
        end

        url = Rbak::Storage::GoogleDriveUploader.authorize_url(client_id: client_id)
        puts "\n1. Abre esta URL en tu navegador y autoriza el acceso a Google Drive:\n\n#{url}\n"
        puts "\n2. Al redirigir a http://localhost/?code=..., copia el parámetro 'code' de la URL."
        print "Pega el code aquí: "
        code = $stdin.gets&.strip

        data = Rbak::Storage::GoogleDriveUploader.exchange_code(
            client_id: client_id,
            client_secret: client_secret,
            code: code
        )

        puts "\nRefresh Token obtenido:\n#{data['refresh_token']}\n"
    end
end
