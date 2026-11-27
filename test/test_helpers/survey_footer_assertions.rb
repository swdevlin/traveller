# Shared checks for the footer of the survey forms: the service's name, the survey dates (left blank to be written in)
# and the form number, all below the page's content. A test class using it defines `footer_page`, the page to
# check.
module SurveyFooterAssertions
  def self.included(base)
    base.test 'the footer has the service name and the survey dates, ruled for writing in' do
      assert_survey_footer(footer_page)
    end

    base.test 'the survey dates are not among the headline figures' do
      texts = footer_page.items.grep(HandoutCanvas::Text)

      assert_equal 1, texts.count { |item| item.text == 'INITIAL SURVEY' }
      assert_equal 1, texts.count { |item| item.text == 'LAST UPDATED' }
    end
  end

  def assert_survey_footer(page)
    texts = page.items.grep(HandoutCanvas::Text)
    footer = texts.select do |item|
      ['IMPERIAL INTERSTELLAR SCOUT SERVICE', 'INITIAL SURVEY', 'LAST UPDATED'].include?(item.text) ||
        item.text.start_with?('FORM ')
    end
    content = texts - footer

    assert_equal ['IMPERIAL INTERSTELLAR SCOUT SERVICE', 'INITIAL SURVEY', 'LAST UPDATED', 'FORM'],
                 footer.sort_by(&:x).map { |item| item.text.start_with?('FORM ') ? 'FORM' : item.text }
    assert_equal 1, footer.map(&:y).uniq.size, 'the footer is on one line'
    assert_operator footer.first.y, :>, content.map(&:y).max, 'the footer is below the content'

    dates = footer.select { |item| ['INITIAL SURVEY', 'LAST UPDATED'].include?(item.text) }.sort_by(&:x)
    rules = page.items.grep(HandoutCanvas::Rect).select { |rect| rect.y > footer.first.y && rect.height < 0.3 }.sort_by(&:x)
    assert_equal 2, rules.size, 'a ruled space for each date'
    dates.zip(rules).each do |label, rule|
      assert_operator rule.x, :>, label.x, 'the space is after its label'
      assert_operator rule.x + rule.width, :<=, page.width - 10.0
    end
    assert_operator dates.last.x, :>, rules.first.x + rules.first.width, 'the second label is after the first space'
  end
end
