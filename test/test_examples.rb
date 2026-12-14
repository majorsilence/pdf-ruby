# frozen_string_literal: true

require 'test_helper'
require 'fileutils'
require 'open3'
require 'rbconfig'

# Runs every script in Examples/, without and with the optional font and JPEG inputs.
class TestExamples < Minitest::Test
  ROOT = File.expand_path('..', __dir__)
  JPEG = File.join(ROOT, 'test', 'fixtures', 'rgb-3x2.jpg')
  OPTIONAL = %w[CUSTOM_FONT_PATH UNICODE_FONT_PATH RTL_FONT_PATH JPEG_PATH IMAGE_PATH IMAGE_DIR FONT_DIR].freeze

  Dir[File.join(ROOT, 'Examples', '*.rb')].sort.each do |example|
    name = File.basename(example, '.rb')

    define_method("test_#{name}") do
      run_example(example, OPTIONAL.to_h { [_1, nil] })
    end

    define_method("test_#{name}_with_inputs") do
      run_example(example, {
        'CUSTOM_FONT_PATH' => FONT_PATH, 'UNICODE_FONT_PATH' => FONT_PATH, 'RTL_FONT_PATH' => FONT_PATH,
        'FONT_DIR' => File.dirname(FONT_PATH), 'JPEG_PATH' => JPEG, 'IMAGE_PATH' => JPEG, 'IMAGE_DIR' => nil
      })
    end
  end

  private

  # Run from a copy so that the examples' output/ directory stays out of the repository.
  def run_example(example, env)
    Dir.mktmpdir do |dir|
      FileUtils.cp(example, FileUtils.mkdir_p(File.join(dir, 'Examples')).first)
      script = File.join(dir, 'Examples', File.basename(example))
      out, status = Open3.capture2e(env.merge('PDFNATIVE_LIB' => File.expand_path(LIB_PATH)),
                                    RbConfig.ruby, '-I', File.join(ROOT, 'lib'), script)
      assert status.success?, out
      pdfs = Dir[File.join(dir, 'Examples', 'output', '*.pdf')]
      refute_empty pdfs, 'example wrote no PDF'
      pdfs.each { assert_equal '%PDF-', File.binread(_1, 5) }
    end
  end
end
