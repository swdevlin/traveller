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
    @world.hydrographics = { 'code' => 6, 'liquid' => 'Water', 'percentage' => 62, 'geography' => 'ocean',
                             'distribution' => { 'roll' => 5, 'description' => 'Mixed', 'effect' => 'Mix of major and minor bodies' },
                             'previousLiquid' => nil }
    @world.save!(validate: false)
    OrbitSequenceAssigner.new(@system).assign!
  end

  def form(theme: nil) = WorldSurveyForm.new(@world.reload, @campaign, theme: theme)

  # The text on `page`, or on every page.
  def texts(page = nil) = (page ? [page] : form.pages).flat_map { |each| each.items.grep(HandoutCanvas::Text).map(&:text) }

  def value_after(label, all = texts) = all[all.rindex(label) + 1]

  # How far apart, in millimetres, the baselines of one row of a table can be: text shrunk to fit its cell sits a
  # little higher. Well under the smallest row height.
  ROW_BASELINE_TOLERANCE = 1.0

  # The text on the line of a table that holds `text`, from left to right. A table is drawn a column at a time, so
  # its rows cannot be read from the order of the text.
  def table_row(text, page = form.pages.first)
    items = page.items.grep(HandoutCanvas::Text)
    y = items.find { |item| item.text == text }.y
    items.select { |item| (item.y - y).abs < ROW_BASELINE_TOLERANCE }.sort_by(&:x).map(&:text)
  end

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

  test 'the sections follow the UWP, then the other properties' do
    @world.update!(starport_code: 'A')
    all = form.pages.flat_map { |page| texts(page) }
    order = ['STARPORT', 'SIZE', 'ATMOSPHERE', 'HYDROGRAPHICS', 'ORBIT', 'ROTATION', 'JUMP SHADOW', 'TEMPERATURE', 'LIFE',
             'RESOURCES AND HABITABILITY']

    assert_equal order, order.sort_by { |heading| all.index(heading) }
  end

  test 'with moons, the diagram is above the moons table' do
    Moon.new(star_system: @system, orbiting: @world, orbit: 22.0, size_code: '5', diameter: 3000.0)
        .save!(validate: false)
    page = form.pages.last
    diagram = page.items.grep(HandoutCanvas::Image).sole
    moons = page.items.grep(HandoutCanvas::Text).find { |item| item.text == 'MOONS' }

    assert_operator diagram.y + diagram.height, :<=, moons.y
    assert_includes texts(page), 'NOT TO SCALE'
  end

  test 'with moons, the last sections and the cities are in a column at the left, with the diagram beside them' do
    Moon.new(star_system: @system, orbiting: @world, orbit: 22.0, size_code: '5', diameter: 3000.0)
        .save!(validate: false)
    @world.cities.create!(name: 'Lowtown', population: 40_000)
    page = form.pages.last
    diagram = page.items.grep(HandoutCanvas::Image).sole
    headings = page.items.grep(HandoutCanvas::Text)
    at = ->(title) { headings.find { |item| item.text == title } }

    assert_operator diagram.x, :>, page.width / 2, 'in the right column'
    assert_equal at.call('MAJOR CITIES').x, at.call('RESOURCES AND HABITABILITY').x
    assert_operator at.call('RESOURCES AND HABITABILITY').y, :<, at.call('MAJOR CITIES').y
    assert_operator diagram.y, :<, at.call('MAJOR CITIES').y, 'beside the sections as well as the cities'
  end

  test 'a section of the UWP has its code in a readout box at the right of its heading' do
    page = form.pages.first
    size = page.items.grep(HandoutCanvas::Text).find { |item| item.text == 'SIZE' }
    readout = page.items.grep(HandoutCanvas::Text).find { |item| item.font == :display && (item.y - size.y).abs < 3 }
    box = page.items.grep(HandoutCanvas::Rect).find { |item| item.stroke && (item.y - size.y).abs < 5 }

    assert_equal '5', readout.text, 'from the UWP X566000-0'
    assert_operator box.x, :>, size.x
    assert_operator readout.x, :>, box.x
    assert_nil page.items.grep(HandoutCanvas::Text).find { |item| item.text == 'ORBIT' && item.font == :display }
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

  test 'the sections are two side by side, and flow up to fill the place of one left out' do
    headings = form.pages.first.items.grep(HandoutCanvas::Text)
    at = ->(title) { headings.find { |item| item.text == title } }

    assert_equal at.call('SIZE').y, at.call('ATMOSPHERE').y
    assert_operator at.call('ATMOSPHERE').x, :>, at.call('SIZE').x

    @world.update_columns(data: @world.data.except('atmosphere'))
    headings = form.pages.first.items.grep(HandoutCanvas::Text)

    assert_nil at.call('ATMOSPHERE')
    assert_equal at.call('SIZE').y, at.call('HYDROGRAPHICS').y
    assert_operator at.call('HYDROGRAPHICS').x, :>, at.call('SIZE').x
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
    assert_equal ApplicationController.helpers.atmosphere_description(6), value_after('TYPE', all)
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
    # The survival requirement's label wraps in a column, so its first line is the one on the row.
    assert_operator at.call('TAINTS').y, :>, at.call('SURVIVAL').y, 'on a row of its own'
    assert_equal at.call('ATMOSPHERE').x, at.call('TAINTS').x
  end

  test 'the atmosphere fills its rows: its figures on one, then no taints beside the composition' do
    items = form.pages.first.items.grep(HandoutCanvas::Text)
    y = ->(label) { items.select { |item| item.text == label }.last.y }

    assert_equal [y.call('TYPE')], [y.call('PRESSURE (BAR)'), y.call('O2 (BAR)'), y.call('SURVIVAL')].uniq
    assert_equal y.call('TAINTS'), y.call('COMPOSITION')
  end

  test 'the size figures share one row' do
    items = form.pages.first.items.grep(HandoutCanvas::Text)
    y = ->(label) { items.find { |item| item.text == label }.y }

    assert_equal 1, ['DIAMETER (KM)', 'DENSITY (⊕)', 'GRAVITY (G)', 'MASS (⊕)'].map { |label| y.call(label) }.uniq.size
  end

  test 'hydrographics' do
    all = texts

    assert_equal '62%', value_after('COVERAGE', all)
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
    assert_equal 'No', value_after('TIDAL EFFECT', all)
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

    assert_equal '31,400,000', value_after('TOTAL', all)
    assert_equal '9,200,000', value_after('MAJOR CITY POPULATION', all)
    assert_not_includes all, 'CONCENTRATION'
    assert_not_includes all, 'URBANISATION'
  end

  test 'major cities are listed largest first, with their count on the heading line' do
    @world.cities.create!(name: 'Lowtown', population: 40_000)
    @world.cities.create!(name: 'Highport', population: 2_500_000, city_type: 'Ar', capital_designation: 'Cw')
    @world.cities.create!(population: 120_000)
    all = texts

    assert_includes all, 'MAJOR CITIES'
    assert_includes all, 'TOTAL CITIES: 3'
    assert_operator all.index('Highport'), :<, all.index('City 2')
    assert_operator all.index('City 2'), :<, all.index('Lowtown')
    assert_equal ['Highport', 'Arcology, sealed city', 'World capital', '2,500,000'], table_row('Highport')
  end

  test 'the cities table leaves out the type and capital columns when no city has either' do
    @world.cities.create!(name: 'Lowtown', population: 40_000)
    all = texts

    assert_equal %w[CITY POPULATION], table_row('CITY')
    assert_not_includes all, 'CAPITAL'
    assert_equal %w[Lowtown 40,000], table_row('Lowtown')
  end

  test 'the cities table keeps to a column' do
    @world.cities.create!(name: 'Lowtown', population: 40_000)
    page = form.pages.first
    heading = page.items.grep(HandoutCanvas::Text).find { |item| item.text == 'MAJOR CITIES' }
    rule = page.items.grep(HandoutCanvas::Rect).find { |item| item.x == heading.x && item.y > heading.y }
    column = (page.width - (2 * WorldSurveyForm::MARGIN) - WorldSurveyForm::COLUMN_GAP) / 2

    assert_in_delta column, rule.width, 0.001
  end

  test 'government comes before life' do
    @world.update!(population: { 'code' => 7 })
    @world.government = { 'code' => 2 }
    @world.save!(validate: false)
    all = texts

    assert_operator all.index('GOVERNMENT'), :<, all.index('LIFE')
  end

  test 'there is no cities section without cities' do
    assert_not_includes texts, 'MAJOR CITIES'
  end

  test 'a long list of cities fits the page and says how many are left out' do
    120.times { |index| @world.cities.create!(name: "Town #{index}", population: 1000 + index) }
    page = form.pages.last
    bottom = page.items.grep(HandoutCanvas::Rect).map { |rect| rect.y + rect.height }.max

    assert_operator form.pages.size, :<=, 2
    assert_operator bottom, :<=, page.height - WorldSurveyForm::MARGIN + 0.01
    assert_includes texts(page), 'Town 119'
    assert(texts(page).any? { |text| text.match?(/\A\+ \d+ more\z/) })
  end

  test 'law and tech levels are given by what they mean, without their breakdowns, with their codes in the readouts' do
    tech_levels(:two).update!(descriptor: 'Pre-Industrial', short_description: 'Bronze and iron.')
    @world.update!(population: { 'code' => 7 })
    @world.law_level = { 'code' => 2, 'criminalLaw' => 1 }
    @world.tech_level = { 'code' => 2 }
    @world.save!(validate: false)
    all = texts

    assert_includes all.join(' '), 'Weapons and armour: MyString. MyString.', 'the law in a sentence'
    assert_not_includes all, 'WEAPONS'
    assert_not_includes all, 'CRIMINAL LAW'
    assert_includes all.join(' '), 'Pre-Industrial — Bronze and iron.'
    assert_not_includes all, 'ERA'
    assert_equal 1, all.count('LAW LEVEL'), 'just the heading'
    assert_equal 1, all.count('TECH LEVEL'), 'just the heading'
    assert_not_includes all, 'ECONOMIC LAW'
  end

  test 'a law level beyond those the table describes has the closest weapons and armour' do
    LawLevel.create!(code: 13, weapons: '', armour: '', criminal_law: 'Paramilitary law enforcement')
    @world.update!(population: { 'code' => 7 })
    @world.law_level = { 'code' => 13 }
    @world.save!(validate: false)
    all = texts

    assert_includes all.join(' '), 'Weapons and armour: MyString. Paramilitary law enforcement.'
  end

  test 'government is given by its type and description, without its breakdown' do
    @world.update!(population: { 'code' => 7 })
    @world.government = { 'code' => 2, 'authority' => 'L', 'centralisation' => 'F', 'judicial' => 'D',
                          'executive' => 'R', 'legislative' => 'S' }
    @world.save!(validate: false)
    all = texts

    assert_equal governments(:two).government_type, value_after('TYPE', all[all.index('GOVERNMENT')..])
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
    page = form.pages.last
    bottom = page.items.grep(HandoutCanvas::Rect).map { |rect| rect.y + rect.height }.max

    assert_operator form.pages.size, :<=, 2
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

  def store_map(width = 40, height = 20)
    png = Vips::Image.black(width, height).pngsave_buffer
    @world.store_uploaded_map(Struct.new(:tempfile, :original_filename, :content_type, :size)
                              .new(StringIO.new(png), 'map.png', 'image/png', png.bytesize))
  end

  def add_moons(count)
    count.times do |index|
      moon = Moon.new(star_system: @system, orbiting: @world, orbit: 2.0 + index, eccentricity: 0.1, size_code: '3',
                      diameter: 1000.0)
      moon.skip_import_callbacks = true
      moon.save!(validate: false)
    end
  end

  def heading(page, title) = page.items.grep(HandoutCanvas::Text).find { |item| item.text == title }

  test 'there is no map section without a map' do
    assert_equal 1, form.pages.size
    assert_not_includes texts, 'SURFACE MAP'
  end

  test 'the map is at the top of page one, above the sections' do
    store_map
    page = form.pages.first
    image = page.items.grep(HandoutCanvas::Image).first

    assert_match(%r{\Adata:image/png;base64,}, image.href)
    assert_in_delta 2.0, image.width / image.height, 0.001
    assert_operator heading(page, 'SURFACE MAP').y, :<, image.y
    assert_operator image.y + image.height, :<=, heading(page, 'SIZE').y
    assert_not(texts(page).any? { |text| text.include?('· SURFACE MAP') }, 'no caption')
  end

  test 'the port briefing comes after the map and stays inside the page' do
    store_map
    page = form.pages.find { |each| heading(each, 'PORT BRIEFING') }
    briefing = heading(page, 'PORT BRIEFING')

    assert_operator briefing.y, :<, page.height - WorldSurveyForm::MARGIN
    return unless page == form.pages.first

    image = page.items.grep(HandoutCanvas::Image).first
    assert_operator image.y + image.height, :<=, briefing.y
  end

  test 'the form flows onto a second page, and never a third' do
    store_map
    add_moons(30)
    40.times { |index| @world.cities.create!(name: "Town #{index}", population: 1000 + index) }
    @world.update_columns(player_notes: Array.new(60) { |index| "Line #{index} of the briefing." }.join("\n\n"))
    pages = form.pages

    assert_equal 2, pages.size
    assert_includes texts(pages.first), 'SURFACE MAP'
    assert_includes texts(pages.last), 'MOONS'
    assert_includes texts(pages.last), 'MAJOR CITIES'
  end

  test 'a part that does not fit on page one starts page two' do
    store_map
    add_moons(30)
    pages = form.pages

    assert_equal 2, pages.size
    assert_not_includes texts(pages.first), 'MOONS'
    assert_includes texts(pages.last), 'MOONS'
  end

  test 'the sections of the UWP stay on page one, with the map made smaller if need be' do
    tech_levels(:two).update!(descriptor: 'Pre-Industrial', short_description: 'Bronze and iron.')
    @world.update!(starport_code: 'A', population: { 'code' => 7, 'censusPopulation' => 31_400_000 })
    @world.government = { 'code' => 2 }
    @world.law_level = { 'code' => 2 }
    @world.tech_level = { 'code' => 2 }
    @world.save!(validate: false)
    store_map(40, 40)
    page = form.pages.first

    assert_includes texts(page), 'SURFACE MAP'
    assert_includes texts(page), 'LAW LEVEL'
    assert_includes texts(page), 'TECH LEVEL'
  end
end
