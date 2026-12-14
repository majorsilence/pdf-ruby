# frozen_string_literal: true

# These are integration tests against the real pdfnative library. They never skip:
# a missing library or font is a failure, so a green run always means PDFs were made.
#
#   PDFNATIVE_LIB=/path/to/pdfnative.so bundle exec rake test
#
# PDF_TEST_FONT may name any TrueType font (default: DejaVu Sans, package fonts-dejavu-core).

require 'minitest/autorun'
require 'tmpdir'
require 'zlib'
require 'majorsilence_pdf'

LIB_PATH = ENV.fetch('PDFNATIVE_LIB', '')
abort 'PDFNATIVE_LIB must be set to the path of the pdfnative shared library.' unless File.file?(LIB_PATH)

FONT_PATH = ENV.fetch('PDF_TEST_FONT', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf')
abort "Test font not found: #{FONT_PATH} (set PDF_TEST_FONT)." unless File.file?(FONT_PATH)
