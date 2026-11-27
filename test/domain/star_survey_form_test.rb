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
  end

  def add_planet(type, orbit)
    type.constantize.new(star_system: @system, orbiting: @primary, orbit: orbit, au: orbit, eccentricity: 0.1,
                         size_code: '6').tap { |body| body.save!(validate: false) }
  end

  def form(star = @primary) = StarSurveyForm.new(star.reload, @campaign)

  def texts(star = @primary) = form(star).pages.first.items.grep(HandoutCanvas::Text).map(&:text)

  def schematic(star = @primary) = form(star).pages.first.items.grep(HandoutCanvas::Subway).first

  def value_after(label, all = texts) = all[all.index(label) + 1]

  test 'has the star form title and number' do
    all = texts

    assert_includes all, 'CAMPAIGN ONE // IISS CLASS IV SURVEY · STAR'
    assert_includes all, 'FORM 0407F-IV PART P'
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

  test 'is a single page with no map' do
    assert_equal 1, form.pages.size
    assert_empty form.pages.first.items.grep(HandoutCanvas::Image)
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

  test 'a star that orbits another has its orbit and names the star it orbits' do
    all = texts(@secondary)

    assert_includes all, 'ORBIT'
    assert_equal 'G7 V', value_after('ORBITING', all)
    assert_equal '6.1', value_after('ORBIT#', all)
    assert_equal '5.68', value_after('AU', all)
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

  test 'the orbiting bodies have one heading, with the schematic above the table and under the properties' do
    page = form.pages.first
    texts = page.items.grep(HandoutCanvas::Text)
    map = page.items.grep(HandoutCanvas::Subway).first
    properties = texts.find { |item| item.text == 'STELLAR PROPERTIES' }
    heading = texts.find { |item| item.text == 'ORBITING BODIES' }
    table = texts.find { |item| item.text == 'OBJECT' }

    assert map, 'expected a schematic'
    assert_equal 1, texts.count { |item| item.text == 'ORBITING BODIES' }
    assert_not_includes texts.map(&:text), 'ORBITING OBJECTS'
    assert_in_delta page.width - (2 * StarSurveyForm::MARGIN), map.width, 0.001
    assert_operator properties.y, :<, heading.y
    assert_operator heading.y, :<, map.y
    assert_operator map.y + map.height, :<=, table.y
  end

  test 'the schematic holds the star\'s own objects but not those orbiting a star that orbits it' do
    secondary_planet = StellarObject.new(star_system: @system, orbiting: @secondary, orbit: 0.5, au: 0.5,
                                         eccentricity: 0.1, size_code: '5', type: 'TerrestrialPlanet')
    secondary_planet.save!(validate: false)
    targets = schematic.layout.nodes.filter_map(&:url_target)

    assert_includes targets, @near
    assert_includes targets, @secondary
    assert_not_includes targets, secondary_planet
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

  test 'a star with nothing in orbit has neither the table nor the schematic' do
    assert_not_includes texts(@secondary), 'ORBITING BODIES'
    assert_nil schematic(@secondary)
  end

  test 'a long list of bodies fits the page and says how many are left out' do
    80.times { |index| add_planet('TerrestrialPlanet', 6.0 + (index / 10.0)).tap { |body| body.update_columns(orbit_sequence: "A #{index}") } }
    page = form.pages.first
    bottom = page.items.grep(HandoutCanvas::Rect).map { |rect| rect.y + rect.height }.max

    assert_operator bottom, :<=, page.height - StarSurveyForm::MARGIN + 0.01
    assert(page.items.grep(HandoutCanvas::Text).any? { |text| text.text.match?(/\A\d+ more bodies not shown\z/) })
  end

  test 'the port briefing holds the player notes and never the referee notes' do
    all = texts

    assert_includes all, 'PORT BRIEFING'
    assert_includes all, 'Flare activity is common'
    assert_not(all.any? { |text| text.include?('hidden base') })
    assert_not_includes all, 'REFEREE COPY'
  end
end
