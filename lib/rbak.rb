# frozen_string_literal: true

require "pathname"
require_relative "rbak/version"
require_relative "rbak/configuration"
require_relative "rbak/dumpers/database_dumper"
require_relative "rbak/dumpers/postgres_dumper"
require_relative "rbak/dumpers/mysql_dumper"
require_relative "rbak/dumpers/archive_dumper"
require_relative "rbak/storage"
require_relative "rbak/backup_runner"
require_relative "rbak/railtie" if defined?(Rails::Railtie)

module Rbak
    class Error < StandardError; end
    class ConfigurationError < Error; end
    class DumpError < Error; end
    class UploadError < Error; end

    Result = Struct.new(:success, :file_name, :drive_file_id, :size_bytes, :duration_seconds, :encrypted, :error_message, keyword_init: true) do
        def success?
            success
        end
    end

    class << self
        def configuration
            @configuration ||= Configuration.new
        end

        def configure
            yield(configuration)
        end

        def reset_configuration!
            @configuration = Configuration.new
        end

        def run
            BackupRunner.new(configuration).run
        end
    end
end
