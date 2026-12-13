# frozen_string_literal: true

require "fileutils"
require "open3"

module Rbak
    module Dumpers
        class ArchiveDumper
            def initialize(logger:)
                @logger = logger
            end

            def dump_storage(storage_path, output_path)
                path = Pathname.new(storage_path)
                unless path.exist? && path.directory?
                    @logger.warn("[Rbak] Directorio de storage no encontrado (#{path}), omitiendo.")
                    return nil
                end

                entries = Dir.children(path.to_s).reject { |e| e == "." || e == ".." }
                if entries.empty?
                    @logger.info("[Rbak] Directorio de storage vacío (#{path}), omitiendo.")
                    return nil
                end

                @logger.info("[Rbak] Empaquetando Active Storage desde '#{path}'...")
                _stdout, stderr, status = Open3.capture3("tar", "-czf", output_path.to_s, "-C", path.dirname.to_s, path.basename.to_s)

                unless status.success?
                    raise DumpError, "Error empaquetando storage (exit #{status.exitstatus}): #{stderr.strip}"
                end

                output_path
            end

            def dump_extra_paths(paths, root_dir, output_path)
                existing = Array(paths).filter_map do |rel_path|
                    full = Pathname.new(rel_path).absolute? ? Pathname.new(rel_path) : root_dir.join(rel_path)
                    full.exist? ? rel_path.to_s : nil
                end

                if existing.empty?
                    @logger.info("[Rbak] No hay extra_paths existentes para respaldar.")
                    return nil
                end

                @logger.info("[Rbak] Empaquetando archivos extra: #{existing.join(', ')}...")
                staging_dir = Pathname.new(output_path).dirname.join("extra_staging")
                FileUtils.mkdir_p(staging_dir)

                existing.each do |rel_path|
                    src = Pathname.new(rel_path).absolute? ? Pathname.new(rel_path) : root_dir.join(rel_path)
                    dest_rel = Pathname.new(rel_path).absolute? ? Pathname.new(rel_path).basename.to_s : rel_path
                    dest = staging_dir.join(dest_rel)
                    FileUtils.mkdir_p(dest.dirname)
                    FileUtils.cp_r(src.to_s, dest.to_s)
                end

                _stdout, stderr, status = Open3.capture3("tar", "-czf", output_path.to_s, "-C", staging_dir.to_s, ".")
                FileUtils.rm_rf(staging_dir)

                unless status.success?
                    raise DumpError, "Error empaquetando extra_paths (exit #{status.exitstatus}): #{stderr.strip}"
                end

                output_path
            end
        end
    end
end
