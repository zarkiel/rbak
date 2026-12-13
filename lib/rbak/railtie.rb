# frozen_string_literal: true

require "rails/railtie"

module Rbak
    class Railtie < Rails::Railtie
        railtie_name :rbak

        rake_tasks do
            load File.expand_path("tasks/rbak.rake", __dir__)
        end

        config.after_initialize do
            require_relative "jobs/backup_job" if defined?(ActiveJob::Base)
        end
    end
end
