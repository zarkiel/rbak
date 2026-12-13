# frozen_string_literal: true

require_relative "storage/base"
require_relative "storage/google_drive_uploader"

module Rbak
    module Storage
        class << self
            def registry
                @registry ||= {
                    google_drive: GoogleDriveUploader
                }
            end

            def register(name, klass)
                registry[name.to_sym] = klass
            end

            def build(config, logger: nil)
                provider = config.storage_provider

                klass = if provider.is_a?(Class)
                    provider
                else
                    registry[provider.to_sym]
                end

                unless klass
                    raise ConfigurationError, "Proveedor de almacenamiento no registrado: #{provider.inspect}"
                end

                klass.new(config, logger: logger)
            end
        end
    end
end
