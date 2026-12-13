# frozen_string_literal: true

module Rbak
    module Storage
        UploadedFile = Struct.new(:id, :name, :size, :created_time, keyword_init: true)

        class Base
            def initialize(config, logger: nil)
                @config = config
                @logger = logger || config.resolved_logger
            end

            def validate!
                raise NotImplementedError, "#{self.class} debe implementar #validate!"
            end

            def upload(_file_path)
                raise NotImplementedError, "#{self.class} debe implementar #upload(file_path)"
            end

            def list(prefix: nil, page_size: 100)
                raise NotImplementedError, "#{self.class} debe implementar #list"
            end

            def prune!(prefix:, keep_last:)
                raise NotImplementedError, "#{self.class} debe implementar #prune!"
            end
        end
    end
end
