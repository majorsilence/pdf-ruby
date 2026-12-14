# frozen_string_literal: true

require 'test_helper'

FNS = PdfLibrary.load(LIB_PATH)

module PdfAssertions
  # Draw on a one-page document and return the PDF bytes.
  def render(doc_setup = nil)
    doc = PdfDocument.new(FNS)
    doc_setup&.call(doc)
    canvas = doc.add_page(*PAGE_A4)
    yield canvas if block_given?
    canvas.close
    pdf = doc.save_to_memory
    doc.close
    assert pdf.start_with?('%PDF-'), 'not a PDF'
    pdf
  end

  # All stream contents, inflated where compressed.
  def streams(pdf)
    pdf.scan(/stream\r?\n(.*?)\r?\nendstream/mn).map do |(body)|
      body.start_with?('x'.b) ? Zlib::Inflate.inflate(body) : body # 0x78 = zlib header
    end.join("\n")
  end

  def page_count(pdf) = pdf.scan(%r{/Type\s*/Page\b}).size

  def with_style
    style = PdfStyle.new(FNS)
    yield style
  ensure
    style&.close
  end
end

class TestDocument < Minitest::Test
  include PdfAssertions

  def test_text_and_metadata
    setup = ->(doc) { doc.set_title('T').set_author('A').set_subject('S').set_creator('C') }
    pdf = render(setup) do |canvas|
      with_style do |s|
        s.set_size(24).set_bold.set_italic.set_color(10, 20, 200)
         .set_alignment(ALIGN_CENTER).set_decoration(DECOR_UNDERLINE).set_font_family('Times-Roman')
        canvas.draw_text('styled-marker', 100, 100, s.handle)
      end
      canvas.draw_text('default-marker', 72, 200)
    end
    assert_includes streams(pdf), '(styled-marker)'
    assert_includes streams(pdf), '(default-marker)'
    assert_includes pdf, '/Title'
    assert_includes pdf, '/Author'
    assert_equal 1, page_count(pdf)
  end

  def test_save_to_file
    doc = PdfDocument.new(FNS)
    doc.add_page.close
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'out.pdf')
      doc.save(path)
      assert_equal '%PDF-', File.binread(path, 5)
    end
    doc.close
  end

  def test_textbox_returns_overflow_offset
    text = 'word ' * 200
    render do |canvas|
      assert_equal text.length, canvas.draw_textbox(text, 72, 72, 450, 700)
      offset = canvas.draw_textbox(text, 72, 72, 100, 30)
      assert_operator offset, :>, 0
      assert_operator offset, :<, text.length
    end
  end

  def test_shapes_and_link
    plain = streams(render)
    pdf = render do |canvas|
      canvas.draw_line(10, 10, 100, 100, r: 255, g: 128, b: 200, width: 2)
      canvas.draw_rect(10, 10, 50, 50, fill_rgb: [255, 0, 0], stroke_rgb: [0, 0, 255])
      canvas.draw_ellipse(100, 100, 50, 30, fill_rgb: [0, 255, 0])
      canvas.add_link(10, 10, 100, 20, 'https://example.com/marker')
    end
    assert_operator streams(pdf).bytesize, :>, plain.bytesize + 100
    assert_match(/1 0 0 rg/, streams(pdf))
    assert_includes pdf, 'https://example.com/marker'
  end

  def test_table
    pdf = render do |canvas|
      table = PdfTable.new(FNS, [180, 80])
      table.set_header_bg(26, 86, 160).set_alternate_bg(240, 245, 252)
           .set_border(200, 200, 200, 0.5).set_cell_padding(5)
           .add_row('Product', 'Qty').add_row('cell-marker', 3)
      canvas.draw_table(table.handle, 72, 100)
      table.close
    end
    assert_includes streams(pdf), '(cell-marker)'
    assert_includes streams(pdf), '(3)'
  end

  def test_embedded_font_allows_unicode
    pdf = render do |canvas|
      with_style do |s|
        s.set_font_file(FONT_PATH)
        canvas.draw_text('Ελληνικά → Привет', 72, 100, s.handle)
      end
    end
    assert_includes pdf, '/FontFile2'
  end

  def test_security
    setup = lambda do |doc|
      doc.set_security(user_password: 'u', owner_password: 'o', permissions: PERM_PRINT | PERM_COPY_TEXT)
    end
    assert_includes render(setup), '/Encrypt'
    assert_includes render(->(doc) { doc.set_security(user_password: 'u', aes256: false) }), '/Encrypt'
  end

  def test_merge
    one = render { |c| c.draw_text('first', 72, 72) }
    two = render { |c| c.draw_text('second', 72, 72) }
    merger = PdfMerger.new(FNS)
    merger.add_bytes(one).add_bytes(two)
    merged = merger.save_to_memory
    merger.close
    assert_equal 2, page_count(merged)
    assert_includes streams(merged), '(first)'
    assert_includes streams(merged), '(second)'
  end
end

class TestImages < Minitest::Test
  include PdfAssertions

  def fixture(name) = File.binread(File.join(__dir__, 'fixtures', name))

  def test_raw_rgb
    pixels = [255, 0, 0, 0, 255, 0].pack('C*')
    pdf = render { |c| c.draw_image(pixels, 2, 1, 72, 72, 100, 50) }
    assert_match(%r{/Subtype /Image /Width 2 /Height 1 }, pdf)
  end

  def test_jpeg_dimensions_are_read_from_the_file
    jpeg = fixture('rgb-3x2.jpg')
    pdf = render { |c| c.draw_image(jpeg, 0, 0, 72, 72, 30, 20, is_jpeg: true) }
    assert_match(%r{/Subtype /Image /Width 3 /Height 2 .*/DCTDecode}, pdf)
    assert_includes pdf, jpeg
  end

  def test_bad_image_data_raises
    render do |c|
      assert_raises(ArgumentError) { c.draw_image('abc'.b, 2, 2, 0, 0, 10, 10) }
      assert_raises(ArgumentError) { c.draw_image('not a jpeg'.b, 0, 0, 0, 0, 10, 10, is_jpeg: true) }
      assert_raises(ArgumentError) { c.draw_image(fixture('gray-3x2.jpg'), 0, 0, 0, 0, 10, 10, is_jpeg: true) }
    end
  end
end

# Failures must surface the message from pdf_last_error.
class TestErrors < Minitest::Test
  include PdfAssertions

  def test_unsupported_character_in_builtin_font
    render do |canvas|
      error = assert_raises(RuntimeError) { canvas.draw_text('→', 72, 72) }
      assert_match(/pdf_canvas_draw_text failed: .*U\+2192/, error.message)
    end
  end

  def test_closed_canvas
    doc = PdfDocument.new(FNS)
    canvas = doc.add_page
    canvas.close
    error = assert_raises(RuntimeError) { canvas.draw_text('x', 0, 0) }
    assert_match(/Invalid canvas handle/, error.message)
    doc.close
  end

  def test_missing_font_file
    render do |canvas|
      with_style do |s|
        s.set_font_file('/nonexistent/font.ttf')
        assert_raises(RuntimeError) { canvas.draw_text('x', 0, 0, s.handle) }
      end
    end
  end

  def test_unwritable_path
    doc = PdfDocument.new(FNS)
    doc.add_page.close
    error = assert_raises(RuntimeError) { doc.save('/nonexistent/out.pdf') }
    assert_match(/pdf_doc_save_file failed: \S/, error.message)
    doc.close
  end
end
