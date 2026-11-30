require 'test_helper'

class StarSystemSurveyFormTest < ActiveSupport::TestCase
  include SurveyFooterAssertions

  def footer_page = form

  setup do
    @campaign = campaigns(:one)
    @system = StarSystem.create!(name: 'Zed', parsec: parsecs(:one),
                             player_notes: "The **harbour** is busy.\n\n- one\n- two", referee_notes: 'The ruins are a trap')
    @primary = Star.create!(star_system: @system, stellar_type: 'G', stellar_subtype: 7, stellar_class: 'V', mass: 0.929,
                            temperature: 5440, diameter: 0.967, age: 6.3)
    @companion = Star.create!(star_system: @system, orbiting: @primary, stellar_type: 'G', stellar_subtype: 8,
                              stellar_class: 'V', mass: 0.907, orbit: 0.09, au: 0.036, eccentricity: 0.11, period: 1.841)
    @primary.update!(companion: @companion)
    @secondary = Star.create!(star_system: @system, orbiting: @primary, stellar_type: 'K', stellar_subtype: 8,
                              stellar_class: 'V', mass: 0.626, orbit: 6.1, au: 5.68, eccentricity: 0.08, period: 3150.0)
    OrbitSequenceAssigner.new(@system).assign!
  end

  def form(_ = nil) = StarSystemSurveyForm.new(@system.reload, @campaign)

  def texts(form) = form.items.grep(HandoutCanvas::Text).map(&:text)

  test 'page size follows the campaign setting' do
    assert_equal [215.9, 279.4], [form.width, form.height]

    @campaign.handout_paper_size = 'a4'
    assert_equal [210.0, 297.0], [form.width, form.height]
  end

  test 'shows the address, designation, age and star count' do
    all = texts(form)

    assert_includes all, 'CAMPAIGN ONE // IISS CLASS 0/I SURVEY'
    assert_includes all, 'FORM 0421B-0I'
    assert_includes all, "#{parsecs(:one).sector.name} · #{parsecs(:one).hex_code} · #{parsecs(:one).subsector.name} subsector"
    assert_includes all, 'ZED'
    assert_includes all, '6.3'
    assert_includes all, 'SYSTEM AGE (GYR)'
    assert_includes all, '3'
    assert_includes all, 'n/a'
    assert_includes all, 'No'
  end

  test 'puts the player notes in the port briefing, and never the referee notes' do
    all = texts(form)

    assert_includes all, 'harbour'
    assert_includes all, 'PORT BRIEFING'
    assert_not(all.any? { |text| text.include?('ruins') })
  end

  test 'has no port briefing without player notes' do
    @system.update!(player_notes: nil)

    assert_not_includes texts(form), 'harbour'
    assert_not_includes texts(form), 'PORT BRIEFING'
  end

  test 'the footer does not say referee copy' do
    assert_not_includes texts(form), 'REFEREE COPY'
    assert_not_includes texts(form), 'FIELD RECORD'
  end

  test 'the filename names the system' do
    assert_equal 'zed-class-0-i-survey.pdf', form.filename
  end

  test 'a single star system has one row, with the primary at orbit 0' do
    lone = StarSystem.create!(name: 'Lone', parsec: parsecs(:two))
    Star.create!(star_system: lone, stellar_type: 'M', stellar_subtype: 1, stellar_class: 'V', mass: 0.4)
    OrbitSequenceAssigner.new(lone).assign!

    rows = SurveyStarRows.new(lone.reload).rows

    assert_equal ['A'], rows.map(&:component)
    assert_equal '0', rows.first.orbit
    assert_equal '—', rows.first.period
  end

  test 'a companion gives Aa, Ab and a composite row with summed mass, and a short period is in days' do
    rows = SurveyStarRows.new(@system.reload).rows

    assert_equal ['Aa', 'Ab', 'Aab (A)', 'B', 'AB'], rows.map(&:component)
    assert_equal '1.836', rows[2].mass
    assert_equal '—', rows[2].classification
    assert_equal rows[1].period, rows[2].period
    assert_equal '1.841d', rows[1].period
  end

  test 'a secondary star is followed by a composite row of everything so far' do
    rows = SurveyStarRows.new(@system.reload).rows

    assert_equal '2.462', rows.last.mass
    assert_equal rows[3].orbit, rows.last.orbit
    assert_equal '8.624y', rows[3].period
  end

  test 'numbers are lined up on their decimal points' do
    items = form.items.grep(HandoutCanvas::Text)
    char = StarSystemSurveyForm::VALUE_SIZE * SvgMarkdownLayout::CHAR_RATIO
    point_x = ->(value) { items.find { |t| t.text == value }.then { |t| t.x + (value.index('.') * char) } }

    assert_in_delta point_x.call('0.929'), point_x.call('0.907'), 0.001
    assert_in_delta point_x.call('0.929'), point_x.call('1.836'), 0.001
    assert_in_delta point_x.call('0.036'), point_x.call('5.68') - (0 * char), 3 * char
  end

  test 'each composite row keeps its own label when more stars follow' do
    Star.create!(star_system: @system, orbiting: @primary, stellar_type: 'F', stellar_subtype: 5, stellar_class: 'V',
                 mass: 1.3, orbit: 17.1, au: 1_055_271.0, eccentricity: 0.055, period: 385_000_000.0)
    OrbitSequenceAssigner.new(@system).assign!

    rows = SurveyStarRows.new(@system.reload).rows

    assert_equal ['Aa', 'Ab', 'Aab (A)', 'B', 'AB', 'C', 'ABC'], rows.map(&:component)
  end

  test 'long entries stay inside the page' do
    Star.create!(star_system: @system, orbiting: @primary, stellar_type: 'F', stellar_subtype: 5, stellar_class: 'V',
                 mass: 1.3, orbit: 17.1, au: 1_055_271.0, eccentricity: 0.055, period: 385_000_000.0)
    OrbitSequenceAssigner.new(@system).assign!
    page = form(@system)

    page.items.grep(HandoutCanvas::Text).select { |t| t.text.match?(/\A[\d,.]+y?\z/) && t.anchor == 'start' }.each do |t|
      right = t.x + (t.text.length * t.size * SvgMarkdownLayout::CHAR_RATIO)

      assert_operator right, :<=, page.width - StarSystemSurveyForm::MARGIN + 0.001, "#{t.text} overflows the page"
    end
  end

  test 'a group row shows the orbit of its outer star around the primary, not the companion pair orbit' do
    @secondary.update!(companion: Star.create!(star_system: @system, orbiting: @secondary, stellar_type: 'M',
                                               stellar_subtype: 0, stellar_class: 'V', mass: 0.2, orbit: 0.5,
                                               au: 0.2, eccentricity: 0.2, period: 26.3))
    OrbitSequenceAssigner.new(@system).assign!

    rows = SurveyStarRows.new(@system.reload).rows
    by_component = rows.index_by(&:component)

    assert_equal rows.map(&:component).last, 'AB'
    assert_equal by_component['Ba'].period, by_component['AB'].period
    assert_equal '0.5', by_component['Bab (B)'].orbit
    assert_equal '6.1', by_component['AB'].orbit
  end

  test 'periods are left aligned in their cells' do
    items = form.items.grep(HandoutCanvas::Text)
    periods = items.select { |t| t.text.match?(/\A[\d,.]+[dy]\z/) }

    assert_operator periods.size, :>=, 2
    assert_equal 1, periods.map { |t| t.x.round(3) }.uniq.size
  end

  test 'counts stars, not composite rows' do
    assert_equal 3, SurveyStarRows.new(@system.reload).star_count
  end

  test 'a nine star system still fits on the page' do
    extra = Array.new(6) do |index|
      Star.create!(star_system: @system, orbiting: @primary, stellar_type: 'M', stellar_subtype: 2, stellar_class: 'V',
                   mass: 0.3, orbit: 10 + index, au: 20.0 + index, eccentricity: 0.1, period: 9000.0 + index)
    end
    OrbitSequenceAssigner.new(@system).assign!
    assert_equal 9, extra.size + 3

    items = form.items
    bottom = items.grep(HandoutCanvas::Rect).map { |r| r.y + r.height }.max

    assert_operator bottom, :<=, form.height - StarSystemSurveyForm::MARGIN + 0.01
  end
end
