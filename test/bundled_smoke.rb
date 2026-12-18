# frozen_string_literal: true

# Run against an installed platform gem, not this checkout: makes a PDF with the library in the gem.
require 'majorsilence_pdf'

abort 'the gem has no library' unless PdfLibrary.bundled_path
doc = PdfDocument.new(PdfLibrary.load)
canvas = doc.add_page(*PAGE_A4)
canvas.draw_text('Hello', 72, 80, 0)
canvas.close
doc.save('bundled-smoke.pdf')
abort 'not a PDF' unless File.binread('bundled-smoke.pdf', 5) == '%PDF-'
puts "ok: #{PdfLibrary.bundled_path}"
