require 'test_helper'

class WorldSurveyFormTest < ActiveSupport::TestCase
  include SurveyFooterAssertions

  def footer_page = form.pages.first

  setup do
    @campaign = campaigns(:one)
    @system = StarSystem.create!(name: 'Zed', parsec: parsecs(:one))
    @star = Star.create!(star_system: @system, stellar_type: 'G', stellar_subtype: 7, stellar_class: 'V', mass: 0.929,
                         temperature: 5440, diameter: 0.967, age: 6.336)
    @world = TerrestrialPlanet.new(
      star_system: @system, orbiting: @star, name: 'Zed Prime', orbit: 3.1, au: 1.06, eccentricity: 0.1,
      inclination: 0.5, size_code: '6', diameter: 8163.0, mass: 0.27, density: 1.03, gravity: 0.66, period: 294.026,
      rotation: 84.74, axial_tilt: 73.65, albedo: 0.33, greenhouse: 0.59, temperature: 300, resource_rating: 7,
      habitability_rating: 7, biomass_rating: 10, biocomplexity_rating: 5, biodiversity_rating: 7,
      compatibility_rating: 9, player_notes: 'Further investigation required', referee_notes: 'The ruins are a trap', uwp: 'X566000-0'
    )
    @world.atmosphere = { 'code' => 6, 'bar' => 1.042, 'composition' => 'Nitrogen 71%, Oxygen 28%, others 1%',
                          'gases' => [{ 'gas' => 'Nitrogen', 'percentage' => 71 },
                                      { 'gas' => 'Oxygen', 'percentage' => 28 }], 'taint' => { 'code' => '' } }
    @world.hydrographics = { 'code' => 6, 'liquid' => 'Water', 'percentage' => 62, 'distribution' => 5 }
    @world.save!(validate: false)
    OrbitSequenceAssigner.new(@system).assign!
  end

  def form(theme: nil) = WorldSurveyForm.new(@world.reload, @campaign, theme: theme)

  def texts(page = form.pages.first) = page.items.grep(HandoutCanvas::Text).map(&:text)

  def value_after(label, all = texts) = all[all.rindex(label) + 1]

  test 'has the form title and number, the world and its UWP' do
    all = texts

    assert_includes all, 'BIG DRIZZLE // IISS CLASS IV SURVEY'.sub('BIG DRIZZLE', @campaign.name.upcase)
    assert_includes all, 'FORM 0407F-IV PART P'
    assert_includes all, 'ZED PRIME'
    assert_includes all, 'X566000-0'
    assert_equal 'zed-prime-class-iv-survey.pdf', form.filename
  end

  test 'an unnamed world is named for its system and position' do
    @world.update_columns(name: nil)

    assert_includes texts, "ZED #{@world.orbit_sequence}".upcase
  end

  test 'the page size follows the campaign setting' do
    assert_equal [215.9, 279.4], [form.width, form.height]

    @campaign.handout_paper_size = 'a4'
    assert_equal [210.0, 297.0], [form.width, form.height]
  end

  test 'the star is in the orbit section, with no row of system fields under the title' do
    all = texts

    assert_equal 'G7 V', value_after('STAR', all)
    assert_operator all.index('ORBIT'), :<, all.index('STAR')
    %w[PRIMARY\ OBJECT(S) SYSTEM\ AGE\ (GYR) TRAVEL\ ZONE].each { |label| assert_not_includes all, label }
  end

  test 'the location line is just the sector and hex address' do
    parsec = @system.parsec
    all = texts

    assert_includes all, "#{parsec.sector.name} · #{parsec.hex_code}"
    assert_not(all.any? { |text| text.include?('subsector') })
  end

  test 'size comes before orbit, and the jump shadow is under the rotation' do
    all = texts

    assert_operator all.index('SIZE'), :<, all.index('ORBIT')
    assert_operator all.index('ROTATION'), :<, all.index('JUMP SHADOW')
  end

  test 'with moons, a diagram of them is drawn beside the properties, above the moons table' do
    Moon.new(star_system: @system, orbiting: @world, orbit: 22.0, size_code: '5', diameter: 3000.0)
        .save!(validate: false)
    page = form.pages.first
    diagram = page.items.grep(HandoutCanvas::Image).sole
    items = page.items.grep(HandoutCanvas::Text)
    y_of = ->(label) { items.find { |item| item.text == label }.y }

    assert_operator diagram.x, :>, page.width / 2 - 10, 'in the right column'
    assert_operator diagram.y + diagram.height, :<=, y_of.call('MOONS')
    assert_operator y_of.call('JUMP SHADOW'), :>, y_of.call('ROTATION')
    assert_equal items.find { |item| item.text == 'ROTATION' }.x, items.find { |item| item.text == 'JUMP SHADOW' }.x
    assert_includes items.map(&:text), 'NOT TO SCALE'
  end

  test 'orbit and size' do
    all = texts

    assert_equal '3.1', value_after('ORBIT#', all)
    assert_equal '1.06', value_after('AU', all)
    assert_equal '8,163', value_after('DIAMETER (KM)', all)
    assert_equal '0.66', value_after('GRAVITY (G)', all)
    assert_equal '0.27', value_after('MASS (⊕)', all)
  end

  test 'jump shadow gives the distance and the times for 1G to 6G' do
    all = texts
    distance = @world.reload.effective_jump_shadow_km
    times = Object.new.extend(JumpShadowMath).jump_shadow_travel_times(distance)

    assert_includes all, 'JUMP SHADOW'
    assert_equal '816,300', value_after('DISTANCE (KM)', all)
    assert_equal %w[1G 2G 3G 4G 5G 6G], all.grep(/\A\dG\z/)
    assert_equal times.values, all.drop(all.index('6G') + 1).first(6)
    assert_empty all.grep(/\AM\d+\z/)
  end

  test 'a world with no jump shadow has no jump shadow section' do
    @world.update_columns(diameter: nil)

    assert_not_includes texts, 'JUMP SHADOW'
  end

  test 'with no moons, the column flows into the sections below it, leaving no empty place' do
    @world.update!(starport_code: 'A')
    items = form.pages.first.items
    headings = items.grep(HandoutCanvas::Text)
    at = ->(title) { headings.find { |item| item.text == title } }
    # The rule under a heading is as wide as its section.
    rule_width = lambda do |title|
      heading = at.call(title)
      items.grep(HandoutCanvas::Rect).find { |item| item.x == heading.x && (item.y - heading.y - 1.2).abs < 0.01 }.width
    end

    assert_equal at.call('JUMP SHADOW').y, at.call('ATMOSPHERE').y
    assert_operator at.call('ATMOSPHERE').x, :>, at.call('JUMP SHADOW').x
    assert_in_delta rule_width.call('STARPORT'), rule_width.call('JUMP SHADOW'), 0.01
  end

  test 'the sections flow up to fill the place of one left out' do
    @world.update_columns(data: @world.data.except('atmosphere'))
    headings = form.pages.first.items.grep(HandoutCanvas::Text)
    at = ->(title) { headings.find { |item| item.text == title } }

    assert_nil at.call('ATMOSPHERE')
    assert_equal at.call('SIZE').x, at.call('HYDROGRAPHICS').x
    assert_equal at.call('HYDROGRAPHICS').y, at.call('TEMPERATURE').y
    assert_operator at.call('TEMPERATURE').x, :>, at.call('HYDROGRAPHICS').x
  end

  test 'escape velocity is left out' do
    assert_not_includes texts, 'ESCAPE V (KM/S)'
  end

  test 'a period of a year or more is given in years only' do
    assert_equal '294.026d', value_after('PERIOD')

    @world.update!(period: 800.0)
    assert_equal '2.19y', value_after('PERIOD')

    @world.update!(period: 400_000.0)
    assert_equal '1,095y', value_after('PERIOD')
  end

  test 'atmosphere, with the oxygen worked out from the mix' do
    all = texts

    assert_equal '1.042', value_after('PRESSURE (BAR)', all)
    assert_equal '0.292', value_after('O2 (BAR)', all)
    assert_equal ApplicationController.helpers.atmosphere_description(6), value_after('ATMOSPHERE', all)
    assert_equal 'None', value_after('TAINTS', all)
    assert_includes all.join(' '), 'Nitrogen 71%, Oxygen 28%, others 1%'
  end

  test 'a taint is described in words, with no codes and no dice' do
    @world.atmosphere = { 'code' => 7, 'bar' => 1.042, 'gases' => [{ 'gas' => 'Oxygen', 'percentage' => 12 }],
                          'taint' => { 'code' => 'L', 'severity' => 4, 'persistence' => 6 } }
    @world.save!(validate: false)
    all = texts

    assert_includes all.join(' '), 'Low Oxygen — major irritant: filter masks or TL10+ medical intervention ' \
                                   'required. Always present, often milder for a few hours.'
    assert_not(all.any? { |text| text.include?('roll 2D') })

    items = form.pages.first.items.grep(HandoutCanvas::Text)
    at = ->(label) { items.find { |item| item.text == label } }
    assert_operator at.call('TAINTS').y, :>, at.call('SURVIVAL REQUIREMENT').y, 'on a row of its own'
    assert_equal at.call('ATMOSPHERE').x, at.call('TAINTS').x
  end

  test 'the atmosphere fills its rows: its figures on one, then no taints beside the composition' do
    items = form.pages.first.items.grep(HandoutCanvas::Text)
    y = ->(label) { items.select { |item| item.text == label }.last.y }

    assert_equal [y.call('ATMOSPHERE')], [y.call('PRESSURE (BAR)'), y.call('O2 (BAR)'), y.call('SURVIVAL REQUIREMENT')].uniq
    assert_equal y.call('TAINTS'), y.call('COMPOSITION')
  end

  test 'the size figures share one row' do
    items = form.pages.first.items.grep(HandoutCanvas::Text)
    y = ->(label) { items.find { |item| item.text == label }.y }

    assert_equal 1, ['DIAMETER (KM)', 'DENSITY (⊕)', 'GRAVITY (G)', 'MASS (⊕)'].map { |label| y.call(label) }.uniq.size
  end

  test 'hydrographics' do
    all = texts

    assert_equal '62%', value_after('HYDROGRAPHICS', all)
    assert_equal 'Water', value_after('LIQUID', all)
    assert_equal 'Mixed', value_after('DISTRIBUTION', all)
  end

  test 'rotation gives the solar day from the day and the year' do
    sidereal = 84.74
    year = 294.026 * 24
    solar = 1.0 / ((1.0 / sidereal) - (1.0 / year))
    all = texts

    assert_equal '84.74', value_after('SIDEREAL DAY (H)', all)
    assert_equal ApplicationController.helpers.format_precision(solar, precision: 2), value_after('SOLAR DAY (H)', all)
    assert_equal '73.65°', value_after('AXIAL TILT', all)
    assert_equal 'No', value_after('TIDAL LOCK', all)
  end

  test 'a tidally locked world has no solar day' do
    @world.update!(tidal_lock_target: @star)

    assert_not_includes texts, 'SOLAR DAY (H)'
  end

  test 'temperature is in Celsius and Kelvin' do
    assert_equal '27°C | 300K', value_after('MEAN')
  end

  test 'life, resources and habitability' do
    all = texts

    helpers = ApplicationController.helpers
    joined = all.join(' ')

    assert_equal 'Garden world', value_after('BIOMASS', all)
    assert_equal '90%', value_after('COMPATIBILITY', all)
    assert_includes joined, helpers.biocomplexity_description(5)
    assert_includes joined, helpers.biodiversity_description(7)
    assert_includes joined, helpers.resource_rating_description(7)
    assert_includes joined, helpers.habitability_rating_description(7)
  end

  test 'population is given by its figures, not its code' do
    @world.update!(population: { 'code' => 7, 'censusPopulation' => 31_400_000, 'concentrationRating' => 4,
                                 'urbanizationPercentage' => 55, 'majorCityPopulation' => 9_200_000 })
    all = texts

    assert_equal '31,400,000', value_after('POPULATION', all)
    assert_equal '9,200,000', value_after('MAJOR CITY POPULATION', all)
    assert_not_includes all, 'CONCENTRATION'
    assert_not_includes all, 'URBANISATION'
  end

  test 'government is given by its type and description, without its breakdown' do
    @world.update!(population: { 'code' => 7 })
    @world.government = { 'code' => 2, 'authority' => 'L', 'centralisation' => 'F', 'judicial' => 'D',
                          'executive' => 'R', 'legislative' => 'S' }
    @world.save!(validate: false)
    all = texts

    assert_equal governments(:two).government_type, value_after('GOVERNMENT', all)
    assert_equal governments(:two).description, value_after('DESCRIPTION', all)
    %w[AUTHORITY CENTRALISATION JUDICIAL EXECUTIVE LEGISLATIVE].each { |label| assert_not_includes all, label }
  end

  test 'a starport is given by its facilities and charges, not its quality' do
    @world.update!(starport_code: 'B', berthing_cost: 2500, refined_fuel_cost: 500, unrefined_fuel_cost: 100,
                   has_highport: true, shipyard_capability: 'spacecraft')
    all = texts

    assert_equal 1, all.count('STARPORT'), 'just the heading'
    assert_not_includes all, 'Good'
    assert_equal 'Shipyard (spacecraft), Repair', value_after('FACILITIES', all)
    assert_equal 'Cr2,500', value_after('BERTHING', all)
    assert_equal 'Cr500 / Cr100', value_after('FUEL', all)
    assert_equal 'Yes', value_after('HIGHPORT', all)
    assert_equal 'Spacecraft', value_after('SHIPYARD', all)
  end

  test 'a fuel grade that is not sold is a dash in its place' do
    @world.update!(starport_code: 'C', unrefined_fuel_cost: 100)

    assert_equal '— / Cr100', value_after('FUEL')
  end

  test 'a world with no starport has no starport section' do
    assert_not_includes texts, 'STARPORT'

    @world.update!(starport_code: 'X')
    assert_not_includes texts, 'STARPORT'
  end

  test 'an uninhabited world has no population or government sections' do
    all = texts

    assert_not_includes all, 'POPULATION'
    assert_not_includes all, 'GOVERNMENT'
  end

  test 'a section with nothing to show is left out with its heading' do
    @world.update_columns(data: {})
    all = texts

    assert_not_includes all, 'ATMOSPHERE'
    assert_not_includes all, 'HYDROGRAPHICS'
    assert_includes all, 'ORBIT'
  end

  test 'moons are listed, with their counts on the heading line' do
    Moon.new(star_system: @system, orbiting: @world, orbit: 22.0, eccentricity: 0.25, size_code: '5', diameter: 3000.0,
             density: 0.9, mass: 0.02, period: 26.0).save!(validate: false)
    OrbitSequenceAssigner.new(@system).assign!

    rows = SurveySubordinateRows.new(@world.reload).rows

    assert_equal 1, rows.size
    assert_equal '22', rows.first.orbit_pd
    assert_equal '179,586', rows.first.orbit_km
    assert_equal '26 d', rows.first.period
    assert_equal '3,000', rows.first.diameter

    all = texts
    assert_includes all, 'MOONS'
    assert_includes all, 'MOON'
    assert_includes all, 'TOTAL MOONS: 1  ·  SIZE 1+: 1  ·  SIZE S: 0'
  end

  test 'a moon period is in hours under a day, days under a year, and years beyond' do
    moon = Moon.new(star_system: @system, orbiting: @world, orbit: 22.0, size_code: '5', period: 0.5)
    moon.save!(validate: false)

    assert_equal '12 h', SurveySubordinateRows.new(@world.reload).rows.first.period

    moon.period = 26.25
    moon.save!(validate: false)

    assert_equal '26.3 d', SurveySubordinateRows.new(@world.reload).rows.first.period

    moon.period = 803.55
    moon.save!(validate: false)

    assert_equal '2.2 y', SurveySubordinateRows.new(@world.reload).rows.first.period
  end

  test 'periods are set flush right with their units lined up half a space after them' do
    [[22.0, 16.8], [30.0, 91.0], [40.0, 0.5]].each do |orbit, period|
      Moon.new(star_system: @system, orbiting: @world, orbit: orbit, size_code: '5', period: period)
          .save!(validate: false)
    end

    items = form.pages.first.items.grep(HandoutCanvas::Text)
    numbers = items.select { |item| %w[16.8 91 12].include?(item.text) }
    units = items.select { |item| %w[d h].include?(item.text) }

    assert_equal 3, numbers.size
    assert(numbers.all? { |item| item.anchor == 'end' })
    assert_equal 1, numbers.map { |item| item.x.round(3) }.uniq.size, 'the numbers end together'
    assert_equal 1, units.map { |item| item.x.round(3) }.uniq.size, 'the units start together'
    assert_in_delta 0.5 * numbers.first.size * SvgMarkdownLayout::CHAR_RATIO, units.first.x - numbers.first.x, 0.001
  end

  test 'the moons table headings give their units, but the period gives its own, and the orbit is in km only' do
    Moon.new(star_system: @system, orbiting: @world, orbit: 22.0, size_code: '5', diameter: 3000.0, period: 26.0)
        .save!(validate: false)

    all = texts

    ['ORBIT (KM)', 'DIAMETER (KM)', 'DENSITY (⊕)', 'MASS (⊕)', 'PERIOD', 'SIZE (°)'].each do |heading|
      assert_includes all, heading
    end
    assert_not_includes all, 'ORBIT (PD)'
  end

  test 'there are no moons section or diagram without moons' do
    all = texts

    assert_not_includes all, 'MOONS'
    assert_not_includes all, 'NOT TO SCALE'
    assert_empty form.pages.first.items.grep(HandoutCanvas::Image)
  end

  test 'a long list of moons fits the page and says how many are left out' do
    80.times do |index|
      moon = Moon.new(star_system: @system, orbiting: @world, orbit: 2.0 + index, eccentricity: 0.1, size_code: '3',
                      diameter: 1000.0)
      moon.skip_import_callbacks = true # renumbering the moons after each one would take a minute
      moon.save!(validate: false)
    end
    page = form.pages.first
    bottom = page.items.grep(HandoutCanvas::Rect).map { |rect| rect.y + rect.height }.max

    assert_operator bottom, :<=, page.height - WorldSurveyForm::MARGIN + 0.01
    assert(texts(page).any? { |text| text.match?(/\A\+ \d+ more\z/) })
  end

  test 'the port briefing holds the player notes and never the referee notes' do
    all = texts

    assert_includes all, 'PORT BRIEFING'
    assert_includes all, 'Further investigation required'
    assert_not(all.any? { |text| text.include?('ruins') })
  end

  test 'the footer does not say referee copy' do
    assert_not_includes texts, 'REFEREE COPY'
    assert_not_includes texts, 'FIELD RECORD'
  end

  def store_map
    png = Vips::Image.black(40, 20).pngsave_buffer
    @world.store_uploaded_map(Struct.new(:tempfile, :original_filename, :content_type, :size)
                              .new(StringIO.new(png), 'map.png', 'image/png', png.bytesize))
  end

  test 'there is no map section without a map' do
    assert_equal 1, form.pages.size
    assert_not_includes texts, 'SURFACE MAP'
  end

  test 'a map is on the survey page when there is room for it' do
    @world.update_columns(data: {})
    store_map
    pages = form.pages
    image = pages.first.items.grep(HandoutCanvas::Image).first

    assert_equal 1, pages.size
    assert_match(%r{\Adata:image/png;base64,}, image.href)
    assert_in_delta 2.0, image.width / image.height, 0.001
    assert_includes texts(pages.first), 'SURFACE MAP'
    assert_not(texts(pages.first).any? { |text| text.include?('· SURFACE MAP') }, 'no caption')
  end

  test 'a map stays above the port briefing and inside the page' do
    @world.update_columns(data: {})
    store_map
    page = form.pages.first
    image = page.items.grep(HandoutCanvas::Image).first
    briefing = page.items.grep(HandoutCanvas::Text).find { |item| item.text == 'PORT BRIEFING' }

    assert_operator image.y + image.height, :<=, briefing.y
    assert_operator briefing.y, :<, page.height - WorldSurveyForm::MARGIN
  end

  def add_moons(count)
    count.times do |index|
      moon = Moon.new(star_system: @system, orbiting: @world, orbit: 2.0 + index, eccentricity: 0.1, size_code: '3',
                      diameter: 1000.0)
      moon.skip_import_callbacks = true
      moon.save!(validate: false)
    end
  end

  test 'the moons go on a second page when the survey page has no room for them and the map' do
    store_map
    add_moons(30)
    pages = form.pages
    first = texts(pages.first)
    second = texts(pages.last)

    assert_equal 2, pages.size
    assert_includes first, 'SURFACE MAP'
    assert_includes first, 'PORT BRIEFING'
    assert_not_includes first, 'MOONS'
    assert_not_includes first, 'NOT TO SCALE'
    assert_equal 1, pages.first.items.grep(HandoutCanvas::Image).size, 'only the map'

    assert_includes second, 'MOONS'
    assert_includes second, 'NOT TO SCALE'
    assert_not_includes second, 'SURFACE MAP'
    assert_not_includes second, 'PORT BRIEFING'
    diagram = pages.last.items.grep(HandoutCanvas::Image).sole
    heading = pages.last.items.grep(HandoutCanvas::Text).find { |item| item.text == 'MOONS' }
    assert_operator diagram.y + diagram.height, :<=, heading.y
    half = (pages.last.width - (2 * WorldSurveyForm::MARGIN) - WorldSurveyForm::COLUMN_GAP) / 2
    assert_operator diagram.width, :<=, half + 0.001, 'no larger than beside the properties'
    assert_operator diagram.height, :<=, half + 0.001
    assert_in_delta pages.last.width / 2, diagram.x + (diagram.width / 2), 0.001, 'centred'
  end

  test 'the moons go on a page of their own when the sections leave no room for their table' do
    add_moons(2)
    crowded = form
    # The sections fill the survey page, as they do on a world with a starport, population and government.
    crowded.define_singleton_method(:bottom) { @moons_page ? super() : crowded_bottom }
    survey_end = form.pages.first.items.grep(HandoutCanvas::Text).find { |item| item.text == 'MOONS' }.y
    crowded.define_singleton_method(:crowded_bottom) { survey_end + 3.0 }

    pages = crowded.pages

    assert_equal 2, pages.size
    assert_not_includes texts(pages.first), 'MOONS'
    assert_includes texts(pages.last), 'MOONS'
  end

  test 'a long port briefing is set beside the map, so the map stays large' do
    store_map
    briefing = Array.new(8) { 'The thin atmosphere and oppressive heat make extended operations uncomfortable. ' * 2 }
    @world.update_columns(player_notes: briefing.join("\n\n"))
    page = form.pages.first
    map = page.items.grep(HandoutCanvas::Image).sole
    items = page.items.grep(HandoutCanvas::Text)
    y_of = ->(label) { items.find { |item| item.text == label }.y }

    assert_equal 1, form.pages.size
    assert_equal y_of.call('SURFACE MAP'), y_of.call('PORT BRIEFING')
    assert_operator items.find { |item| item.text == 'PORT BRIEFING' }.x, :>, map.x + map.width
    assert_operator map.width, :>=, (page.width - (2 * WorldSurveyForm::MARGIN) - WorldSurveyForm::COLUMN_GAP) / 2 - 0.001
  end

  test 'a short port briefing stays below the map' do
    @world.update_columns(data: {}, player_notes: 'Further investigation required')
    store_map
    page = form.pages.first
    map = page.items.grep(HandoutCanvas::Image).sole
    briefing = page.items.grep(HandoutCanvas::Text).find { |item| item.text == 'PORT BRIEFING' }

    assert_operator briefing.y, :>, map.y + map.height
  end

  test 'the map goes on a second page when even moving the moons leaves it no room' do
    store_map
    add_moons(3)
    @world.update_columns(player_notes: Array.new(60) { |index| "Line #{index} of the briefing." }.join("\n\n"))
    pages = form.pages

    assert_equal 2, pages.size
    assert_includes texts(pages.first), 'MOONS'
    assert_not_includes texts(pages.first), 'SURFACE MAP'
    assert_includes texts(pages.last), 'SURFACE MAP'
    assert_not_includes texts(pages.last), 'MOONS'
  end
end
