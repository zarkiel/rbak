# frozen_string_literal: true

require "open3"

module Rbak
    module Dumpers
        class PostgresDumper < DatabaseDumper
            def dump(output_path)
                db_config = resolve_db_config
                database = extract_database_name!(db_config)

                env = {}
                env["PGPASSWORD"] = db_config[:password].to_s if db_config[:password] && !db_config[:password].to_s.empty?

                cmd = ["pg_dump", "-Fc", "--no-owner", "--no-acl", "-f", output_path.to_s]
                cmd.push("-h", db_config[:host].to_s) if db_config[:host] && !db_config[:host].to_s.empty?
                cmd.push("-p", db_config[:port].to_s) if db_config[:port] && !db_config[:port].to_s.empty?
                cmd.push("-U", db_config[:username].to_s) if db_config[:username] && !db_config[:username].to_s.empty?
                cmd << database

                @logger.info("[Rbak] Generating PostgreSQL dump for '#{database}'...")
                _stdout, stderr, status = Open3.capture3(env, *cmd)

                unless status.success?
                    raise DumpError, "pg_dump failed (exit #{status.exitstatus}): #{stderr.strip}"
                end

                output_path
            end
        end
    end
end
