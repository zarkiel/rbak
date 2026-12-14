# frozen_string_literal: true

require "open3"

module Rbak
    module Dumpers
        class MysqlDumper < DatabaseDumper
            def dump(output_path)
                db_config = resolve_db_config
                database = extract_database_name!(db_config)

                env = {}
                env["MYSQL_PWD"] = db_config[:password].to_s if present?(db_config[:password])

                cmd = [
                    "mysqldump",
                    "--single-transaction",
                    "--routines",
                    "--triggers",
                    "--events",
                    "--no-tablespaces",
                    "--result-file=#{output_path}"
                ]
                cmd.push("-h", db_config[:host].to_s) if present?(db_config[:host])
                cmd.push("-P", db_config[:port].to_s) if present?(db_config[:port])
                cmd.push("-u", db_config[:username].to_s) if present?(db_config[:username])
                cmd.push("-S", db_config[:socket].to_s) if present?(db_config[:socket])
                cmd << database

                @logger.info("[Rbak] Generating MySQL dump for '#{database}'...")
                _stdout, stderr, status = Open3.capture3(env, *cmd)

                unless status.success?
                    raise DumpError, "mysqldump failed (exit #{status.exitstatus}): #{stderr.strip}"
                end

                output_path
            end

            private

            def present?(value)
                value && !value.to_s.empty?
            end
        end
    end
end
