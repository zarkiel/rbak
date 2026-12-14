# frozen_string_literal: true

namespace :rbak do
    desc "Run a full backup (DB, storage, extra_paths) and upload it to the configured provider"
    task run: :environment do
        result = Rbak.run
        if result.success?
            mb = (result.size_bytes.to_f / 1024.0 / 1024.0).round(2)
            puts "[Rbak] OK: #{result.file_name} (#{mb} MB) in #{result.duration_seconds}s | Drive ID: #{result.drive_file_id}"
        else
            warn "[Rbak] ERROR: #{result.error_message}"
            exit 1
        end
    end

    desc "List backups stored in the configured provider"
    task list: :environment do
        config = Rbak.configuration
        config.validate!
        uploader = Rbak::Storage.build(config)
        files = uploader.list(prefix: "#{config.resolved_app_name}_")

        if files.empty?
            puts "[Rbak] No backups found in provider #{config.storage_provider}."
        else
            files.each do |f|
                mb = (f.size.to_f / 1024.0 / 1024.0).round(2)
                puts "#{f.created_time} | #{f.name} | #{mb} MB | ID: #{f.id}"
            end
        end
    end

    desc "Interactive wizard to obtain a Google Drive OAuth2 refresh_token"
    task :auth do
        print "Client ID: "
        client_id = $stdin.gets&.strip
        print "Client Secret: "
        client_secret = $stdin.gets&.strip

        if client_id.to_s.empty? || client_secret.to_s.empty?
            warn "Client ID and Client Secret are required."
            exit 1
        end

        url = Rbak::Storage::GoogleDriveUploader.authorize_url(client_id: client_id)
        puts "\n1. Open this URL in your browser and authorize Google Drive access:\n\n#{url}\n"
        puts "\n2. After redirecting to http://localhost/?code=..., copy the 'code' query parameter from the URL."
        print "Paste the code here: "
        code = $stdin.gets&.strip

        data = Rbak::Storage::GoogleDriveUploader.exchange_code(
            client_id: client_id,
            client_secret: client_secret,
            code: code
        )

        puts "\nRefresh Token obtained:\n#{data['refresh_token']}\n"
    end
end
