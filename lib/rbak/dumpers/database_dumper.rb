# frozen_string_literal: true

module Rbak
    module Dumpers
        class DatabaseDumper
            ADAPTER_MAP = {
                "postgresql" => :postgresql,
                "postgis" => :postgresql,
                "mysql2" => :mysql,
                "trilogy" => :mysql
            }.freeze

            def initialize(logger:)
                @logger = logger
            end

            def self.resolve_db_config
                unless defined?(ActiveRecord::Base)
                    raise DumpError, "ActiveRecord is not available"
                end

                if ActiveRecord::Base.respond_to?(:connection_db_config)
                    ActiveRecord::Base.connection_db_config.configuration_hash.transform_keys(&:to_sym)
                elsif ActiveRecord::Base.respond_to?(:connection_config)
                    ActiveRecord::Base.connection_config.transform_keys(&:to_sym)
                else
                    {}
                end
            end

            def self.detect_adapter(configured_adapter = nil)
                return configured_adapter.to_sym if configured_adapter && !configured_adapter.to_s.strip.empty?

                adapter = resolve_db_config[:adapter].to_s.downcase
                ADAPTER_MAP.fetch(adapter) do
                    raise ConfigurationError, "Unsupported database adapter: #{adapter.empty? ? 'unknown' : adapter}"
                end
            end

            private

            def resolve_db_config
                self.class.resolve_db_config
            end

            def extract_database_name!(db_config)
                database = db_config[:database].to_s
                raise DumpError, "Database name not found in ActiveRecord configuration" if database.empty?

                database
            end
        end
    end
end
