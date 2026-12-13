# frozen_string_literal: true

module Rbak
    class BackupJob < ActiveJob::Base
        queue_as :default

        def perform
            result = Rbak.run
            raise Rbak::Error, result.error_message unless result.success?

            result
        end
    end
end
