require 'test_helper'

class StarSurveyFormTest < ActiveSupport::TestCase
  include SurveyFooterAssertions

  def footer_page = form.pages.first

  setup do
    @campaign = campaigns(:one)
    @system = StarSystem.create!(name: 'Zed', parsec: parsecs(:one))
    @primary = Star.create!(star_system: @system, stellar_type: 'G', stellar_subtype: 7, stellar_class: 'V', mass: 0.929,
                            temperature: 5440, diameter: 0.967, age: 6.336, luminosity: 0.738, hzco: 3.3,
                            minimum_allowable_orbit: 0.61, jump_shadow: 111_360_000.0, player_notes: 'Flare activity is common',
                            referee_notes: 'A hidden base')
    @secondary = Star.create!(star_system: @system, orbiting: @primary, stellar_type: 'K', stellar_subtype: 8,
                              stellar_class: 'V', mass: 0.626, temperature: 3980, diameter: 0.777, orbit: 6.1, au: 5.68,
                              eccentricity: 0.08, inclination: 1.0, period: 3150.0, hzco: 0.92)
    @near = add_planet('TerrestrialPlanet', 1.0)
    @giant = add_planet('GasGiant', 3.5)
    @far = add_planet('TerrestrialPlanet', 5.0)
    OrbitSequenceAssigner.new(@system).assign!
    # Otherwise it still counts its orbit as just changed, and each body added below renumbers the whole system.
    @primary.reload
  end

  def add_planet(type, orbit, renumber: true)
    type.constantize.new(star_system: @system, orbiting: @primary, orbit: orbit, au: orbit, eccentricity: 0.1,
                         size_code: '6').tap do |body|
      body.skip_import_callbacks = !renumber
      body.save!(validate: false)
    end
  end

  def form(star = @primary) = StarSurveyForm.new(star.reload, @campaign)

  def texts(star = @primary) = form(star).pages.first.items.grep(HandoutCanvas::Text).map(&:text)

  def orbit_map(star = @primary) = form(star).pages.first.items.grep(HandoutCanvas::Image).first

  def value_after(label, all = texts) = all[all.index(label) + 1]

  test 'has the star form title and number' do
    all = texts

    assert_includes all, 'CAMPAIGN ONE // IISS CLASS IV SURVEY · STAR'
    assert_includes all, 'FORM 0407F-IV PART S'
    assert_equal "zed-#{@primary.reload.orbit_sequence.downcase}-class-iv-star-survey.pdf", form.filename
  end

  def display_texts(star = @primary) = form(star).pages.first.items.grep(HandoutCanvas::Text).select { |t| t.font == :display }.map(&:text)

  test 'a star with no name is titled with its class, which is not repeated at the right' do
    assert_equal ['G7 V'], display_texts
  end

  test 'a named star is titled with its name and shows its class at the right' do
    @primary.update!(name: 'Zed Prime')
    all = texts

    assert_includes all, 'ZED PRIME'
    assert_equal ['G7 V', 'ZED PRIME'], display_texts.sort
  end

  test 'the location line is just the sector and hex address' do
    parsec = parsecs(:one)

    assert_includes texts, "#{parsec.sector.name} · #{parsec.hex_code}"
  end

  test 'a star has no primary object, travel zone or system age, and so no headline figures' do
    all = texts

    assert_not_includes all, 'PRIMARY OBJECT(S)'
    assert_not_includes all, 'TRAVEL ZONE'
    assert_not_includes all, 'SYSTEM AGE (GYR)'
  end

  test 'is a single page with no surface map' do
    assert_equal 1, form.pages.size
    assert_not_includes texts, 'SURFACE MAP'
  end

  test 'stellar properties' do
    all = texts

    assert_equal '5,440', value_after('TEMPERATURE (K)', all)
    assert_equal '6.34', value_after('AGE (GYR)', all)
    assert_equal '0.929', value_after('MASS (☉)', all)
    assert_equal '0.967', value_after('DIAMETER (☉)', all)
    assert_equal '0.738', value_after('LUMINOSITY (☉)', all)
  end

  test 'a primary star has no orbit section' do
    all = texts

    assert_not_includes all, 'ORBIT'
    assert_equal 'K8 V', value_after('STARS IN ORBIT', all)
  end

  test 'a star that orbits another has its orbit, led by the star it orbits' do
    all = texts(@secondary)

    assert_includes all, 'ORBIT'
    assert_equal 'G7 V', value_after('STAR', all)
    assert_operator all.index('ORBIT'), :<, all.index('STAR')
    assert_operator all.index('STAR'), :<, all.index('ORBIT#')
    assert_not_includes all, 'ORBITING'
    assert_equal '6.1', value_after('ORBIT#', all)
    assert_equal '5.68', value_after('AU', all)

    @primary.update!(name: 'Wolfgang Amadeus Mozart')
    assert_equal 'Wolfgang Amade... (G7 V)', value_after('STAR', texts(@secondary))
  end

  test 'the habitable zone is part of the stellar properties, with the age' do
    all = texts

    assert_not_includes all, 'HABITABLE ZONE'
    assert_equal '3.3', value_after('HZCO', all)
    assert_equal '0.61', value_after('MINIMUM ALLOWABLE ORBIT', all)
  end

  test 'jump shadow gives the star\'s own distance and the times for 1G to 6G' do
    all = texts

    assert_includes all, 'JUMP SHADOW'
    assert_equal '111,360,000', value_after('DISTANCE (KM)', all)
    assert_equal %w[1G 2G 3G 4G 5G 6G], all.grep(/\A\dG\z/)
  end

  test 'the bodies orbiting the star are listed nearest first' do
    rows = SurveyObjectRows.new(@system.reload).rows_orbiting(@primary)

    assert_equal [@near, @giant, @far].map { |body| body.reload.orbit_sequence }, rows.map(&:object)
    assert_includes texts, 'ORBITING BODIES'
  end

  test 'the orbiting bodies have one heading, with the orbit map in the left column and the table in the right' do
    page = form.pages.first
    texts = page.items.grep(HandoutCanvas::Text)
    map = page.items.grep(HandoutCanvas::Image).sole
    properties = texts.find { |item| item.text == 'STELLAR PROPERTIES' }
    heading = texts.find { |item| item.text == 'ORBITING BODIES' }
    table = texts.find { |item| item.text == 'OBJECT' }
    half = (page.width - (2 * StarSurveyForm::MARGIN) - StarSurveyForm::COLUMN_GAP) / 2

    assert_empty page.items.grep(HandoutCanvas::Subway), 'the orbit map, not the schematic'
    assert_equal 1, texts.count { |item| item.text == 'ORBITING BODIES' }
    assert_operator properties.y, :<, heading.y
    assert_operator heading.y, :<, map.y
    assert_operator map.x + map.width, :<=, StarSurveyForm::MARGIN + half + 0.001, 'the map is in the left column'
    assert_operator table.x, :>=, StarSurveyForm::MARGIN + half, 'the table is in the right column'
    # The table's headings are set on the middle of its first row, which starts level with the top of the map.
    assert_operator table.y, :>, map.y, 'side by side'
    assert_operator table.y, :<, map.y + StarSurveyForm::BODY_ROW_HEIGHT, 'side by side'
  end

  test 'the orbiting bodies are counted on the heading line' do
    assert_includes texts, 'TOTAL BODIES: 3  ·  GAS GIANTS: 1  ·  PLANETOID BELTS: 0  ·  TERRESTRIALS: 2'
  end

  test 'the orbit map is captioned not to scale beneath it, at its right' do
    page = form.pages.first
    map = orbit_map
    caption = page.items.grep(HandoutCanvas::Text).find { |item| item.text == 'NOT TO SCALE' }

    assert_not_includes texts, 'MAP NOT TO SCALE'
    assert_operator caption.y, :>, map.y + map.height
    assert_in_delta map.x + map.width, caption.x, 0.001
  end

  test 'the orbiting bodies table leads with the object and its UWP/SAH, and has no orbit number, moons or notes' do
    all = texts
    headings = %w[OBJECT UWP/SAH AU ECC PERIOD]

    assert_equal headings, all.select { |text| headings.include?(text) }.uniq
    %w[ORBIT# SUB MOONS NOTES].each { |heading| assert_not_includes all, heading }
  end

  test 'a gas giant\'s UWP/SAH is its size in words, and a belt\'s is its UWP' do
    belt = add_planet('PlanetoidBelt', 2.0)
    OrbitSequenceAssigner.new(@system).assign!
    all = texts
    assert_includes all, 'Gas giant', 'a gas giant of unknown size'
    assert_includes all, '000', 'a belt with no UWP'

    @giant.update_columns(data: @giant.data.merge('code' => 'GL'))
    belt.update_columns(uwp: 'C000437-9')
    all = texts

    assert_includes all, 'Large gas giant'
    assert_includes all, 'C000437-9'
  end

  test 'the table spans the page when the orbit map cannot be drawn' do
    without_map = Class.new(StarSurveyForm) { private def orbit_map_image = nil }
    page = without_map.new(@primary.reload, @campaign).pages.first
    table = page.items.grep(HandoutCanvas::Text).find { |item| item.text == 'OBJECT' }

    assert_empty page.items.grep(HandoutCanvas::Image)
    assert_in_delta StarSurveyForm::MARGIN, table.x, 3.0
  end

  test 'a star with no jump shadow recorded has no jump shadow section' do
    @primary.update_columns(data: @primary.data.except('jump_shadow'))

    assert_not_includes texts, 'JUMP SHADOW'
  end

  test 'periods in days are to the nearest day in the orbiting bodies' do
    @near.update_columns(data: @near.data.merge('period' => 28.328))
    @far.update_columns(data: @far.data.merge('period' => 1234.567))

    rows = SurveyObjectRows.new(@system.reload, whole_days: true).rows_orbiting(@primary)

    assert_equal '28d', rows.first.period
    assert_equal '3.38y', rows.last.period.sub(/\A([\d.]+)y\z/, '\\1y')
    assert_includes texts, '28d'
    assert_equal '28.328d', SurveyObjectRows.new(@system).rows_orbiting(@primary).first.period
  end

  test 'a star with nothing in orbit has neither the table nor the orbit map' do
    assert_not_includes texts(@secondary), 'ORBITING BODIES'
    assert_nil orbit_map(@secondary)
  end

  test 'a long list of bodies fits the page and says how many are left out' do
    80.times do |index|
      add_planet('TerrestrialPlanet', 6.0 + (index / 10.0), renumber: false).update_columns(orbit_sequence: "A #{index}")
    end
    page = form.pages.first
    bottom = page.items.grep(HandoutCanvas::Rect).map { |rect| rect.y + rect.height }.max

    assert_operator bottom, :<=, page.height - StarSurveyForm::MARGIN + 0.01
    assert(page.items.grep(HandoutCanvas::Text).any? { |text| text.text.match?(/\A\+ \d+ more\z/) })
  end

  test 'the port briefing holds the player notes and never the referee notes' do
    all = texts

    assert_includes all, 'PORT BRIEFING'
    assert_includes all, 'Flare activity is common'
    assert_not(all.any? { |text| text.include?('hidden base') })
    assert_not_includes all, 'REFEREE COPY'
  end
end
