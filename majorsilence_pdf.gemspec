# frozen_string_literal: true

require_relative 'lib/majorsilence_pdf/version'

Gem::Specification.new do |spec|
  spec.name        = 'majorsilence_pdf'
  spec.version     = MajorsilencePdf::VERSION
  spec.authors     = ['Peter Gill']
  spec.email       = ['peter@majorsilence.com']

  spec.summary     = 'Ruby bindings for the Majorsilence PDF library'
  spec.description = 'Ruby wrapper for the Majorsilence PDF native library -- create PDF documents ' \
                      'in-process via an AOT-compiled shared library (Fiddle FFI), no .NET runtime ' \
                      'required. Supports text styling, shapes, images, tables, fonts, encryption, ' \
                      'annotations, hyperlinks, and PDF merging.'
  spec.homepage    = 'https://github.com/majorsilence/Reporting'
  spec.licenses    = ['MIT', 'Apache-2.0', 'BSD-2-Clause']

  spec.metadata['homepage_uri']          = spec.homepage
  spec.metadata['source_code_uri']       = 'https://github.com/majorsilence/pdf-ruby'
  spec.metadata['changelog_uri']         = 'https://github.com/majorsilence/pdf-ruby/releases'
  spec.metadata['bug_tracker_uri']       = 'https://github.com/majorsilence/pdf-ruby/issues'
  spec.metadata['rubygems_mfa_required'] = 'true'

  spec.required_ruby_version = '>= 3.0'

  spec.files = Dir['lib/**/*.rb'] + Dir['LICENSE*'] + ['README.md']
  spec.require_paths = ['lib']

  # fiddle was removed from default gems in Ruby 4.0; pdf_native.rb needs it explicitly.
  spec.add_dependency 'fiddle', '~> 1.1'

  spec.add_development_dependency 'minitest', '~> 5.0'
  spec.add_development_dependency 'rake', '~> 13.0'
end
