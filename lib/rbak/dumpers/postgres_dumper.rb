# frozen_string_literal: true

require "open3"

module Rbak
    module Dumpers
        class PostgresDumper
            def initialize(logger:)
                @logger = logger
            end

            def dump(output_path)
                db_config = resolve_db_config
                database = db_config[:database].to_s
                raise DumpError, "No se encontró el nombre de la base de datos en ActiveRecord" if database.empty?

                env = {}
                env["PGPASSWORD"] = db_config[:password].to_s if db_config[:password] && !db_config[:password].to_s.empty?

                cmd = ["pg_dump", "-Fc", "--no-owner", "--no-acl", "-f", output_path.to_s]
                cmd.push("-h", db_config[:host].to_s) if db_config[:host] && !db_config[:host].to_s.empty?
                cmd.push("-p", db_config[:port].to_s) if db_config[:port] && !db_config[:port].to_s.empty?
                cmd.push("-U", db_config[:username].to_s) if db_config[:username] && !db_config[:username].to_s.empty?
                cmd << database

                @logger.info("[Rbak] Generando dump PostgreSQL de '#{database}'...")
                _stdout, stderr, status = Open3.capture3(env, *cmd)

                unless status.success?
                    raise DumpError, "Error en pg_dump (exit #{status.exitstatus}): #{stderr.strip}"
                end

                output_path
            end

            private

            def resolve_db_config
                if defined?(ActiveRecord::Base)
                    if ActiveRecord::Base.respond_to?(:connection_db_config)
                        ActiveRecord::Base.connection_db_config.configuration_hash.transform_keys(&:to_sym)
                    elsif ActiveRecord::Base.respond_to?(:connection_config)
                        ActiveRecord::Base.connection_config.transform_keys(&:to_sym)
                    else
                        {}
                    end
                else
                    raise DumpError, "ActiveRecord no está disponible"
                end
            end
        end
    end
end
