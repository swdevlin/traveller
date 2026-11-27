require 'test_helper'

class SvgPdfTest < ActiveSupport::TestCase
  def svg(label) = %(<svg xmlns="http://www.w3.org/2000/svg" width="50mm" height="50mm"><text x="5" y="20">#{label}</text></svg>)

  # The page objects are packed into compressed object streams, so inflate those and count them.
  def page_count(pdf)
    pdf.scan(/stream\r?\n(.*?)\r?\nendstream/m).sum do |(stream)|
      Zlib::Inflate.inflate(stream).scan(%r{/Type\s*/Page\b}).size
    rescue Zlib::Error
      0
    end
  end

  test 'renders one page' do
    pdf = SvgPdf.render_pages([svg('one')])

    assert pdf.start_with?('%PDF')
    assert_equal 1, page_count(pdf)
  end

  test 'renders a page for each svg' do
    pdf = SvgPdf.render_pages([svg('one'), svg('two'), svg('three')])

    assert pdf.start_with?('%PDF')
    assert_equal 3, page_count(pdf)
  end
end
