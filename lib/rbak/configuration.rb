# frozen_string_literal: true

module Rbak
    class Configuration
        attr_accessor :app_name,
                      :include_database,
                      :database_adapter,
                      :include_storage,
                      :storage_path,
                      :extra_paths,
                      :temp_dir,
                      :encryption_password,
                      :storage_provider,
                      :storage_options,
                      :auth_type,
                      :client_id,
                      :client_secret,
                      :refresh_token,
                      :service_account_json_path,
                      :drive_folder_id,
                      :keep_last,
                      :logger

        def initialize
            @app_name = nil
            @include_database = true
            @database_adapter = nil
            @include_storage = true
            @storage_path = nil
            @extra_paths = ["config/master.key"]
            @temp_dir = nil
            @encryption_password = nil
            @storage_provider = :google_drive
            @storage_options = {}
            @auth_type = :oauth2
            @client_id = nil
            @client_secret = nil
            @refresh_token = nil
            @service_account_json_path = nil
            @drive_folder_id = nil
            @keep_last = 10
            @logger = nil
        end

        def resolved_app_name
            return @app_name unless @app_name.to_s.strip.empty?
            return Rails.application.class.module_parent_name.underscore if defined?(Rails) && Rails.application

            "rails_app"
        end

        def resolved_storage_path
            return Pathname.new(@storage_path) unless @storage_path.to_s.strip.empty?
            return Rails.root.join("storage") if defined?(Rails) && Rails.root

            Pathname.pwd.join("storage")
        end

        def resolved_temp_dir
            return Pathname.new(@temp_dir) unless @temp_dir.to_s.strip.empty?
            return Rails.root.join("tmp", "rbak") if defined?(Rails) && Rails.root

            Pathname.pwd.join("tmp", "rbak")
        end

        def resolved_logger
            return @logger if @logger
            return Rails.logger if defined?(Rails) && Rails.logger

            require "logger"
            Logger.new($stdout)
        end

        def validate!
            if @database_adapter && !@database_adapter.to_s.strip.empty?
                unless %i[postgresql mysql].include?(@database_adapter.to_sym)
                    raise ConfigurationError, "Invalid database_adapter: #{@database_adapter} (use :postgresql or :mysql)"
                end
            end

            Rbak::Storage.build(self).validate!
        end
    end
end
