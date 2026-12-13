# frozen_string_literal: true

require_relative "lib/rbak/version"

Gem::Specification.new do |spec|
    spec.name          = "rbak"
    spec.version       = Rbak::VERSION
    spec.authors       = ["Zarkiel"]
    spec.email         = [""]
    spec.summary       = "Backup eventual de DB PostgreSQL, Active Storage y secretos hacia Google Drive"
    spec.description   = "Gema Rails para respaldos eventuales o programados (PostgreSQL, storage/, claves/env) con subida a Google Drive y rotación automática."
    spec.homepage      = "https://github.com/zarkiel/rbak"
    spec.required_ruby_version = ">= 3.1.0"

    spec.files         = Dir.glob("{lib,README.md}/**/*", File::FNM_DOTMATCH).select { |f| File.file?(f) }
    spec.require_paths = ["lib"]

    spec.add_dependency "google-apis-drive_v3", "~> 0.54"
    spec.add_dependency "googleauth", "~> 1.9"
    spec.add_dependency "railties", ">= 7.0"
    spec.add_dependency "activejob", ">= 7.0"
end
