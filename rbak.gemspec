# frozen_string_literal: true

require_relative "lib/rbak/version"

Gem::Specification.new do |spec|
    spec.name          = "rbak"
    spec.version       = Rbak::VERSION
    spec.authors       = ["Zarkiel"]
    spec.email         = [""]
    spec.summary       = "On-demand and scheduled backups of PostgreSQL/MySQL, Active Storage, and secrets to Google Drive"
    spec.description   = "Rails gem for on-demand or scheduled backups (PostgreSQL, MySQL, storage/, keys/env files) with Google Drive upload, optional AES-256 encryption, and automatic rotation."
    spec.homepage      = "https://github.com/zarkiel/rbak"
    spec.required_ruby_version = ">= 3.1.0"

    spec.files         = Dir.glob("lib/**/*", File::FNM_DOTMATCH).select { |f| File.file?(f) } + %w[README.md README_ES.md]
    spec.require_paths = ["lib"]

    spec.add_dependency "google-apis-drive_v3", "~> 0.54"
    spec.add_dependency "googleauth", "~> 1.9"
    spec.add_dependency "railties", ">= 6.0"
    spec.add_dependency "activejob", ">= 6.0"
end
