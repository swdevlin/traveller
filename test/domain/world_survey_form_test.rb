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
    assert_equal '6 · 8,163', value_after('DIAMETER (KM)', all)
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

  test 'escape velocity follows from the mass and diameter' do
    radius = 8163.0 / 12_742.0
    expected = ApplicationController.helpers.format_precision(11.186 * Math.sqrt(0.27 / radius), precision: 2)

    assert_equal expected, value_after('ESCAPE V (KM/S)')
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
    assert_equal 'None', value_after('TAINTS', all)
    assert_includes all.join(' '), 'Nitrogen 71%, Oxygen 28%, others 1%'
  end

  test 'the taints share a line with the survival requirement and the composition' do
    items = form.pages.first.items.grep(HandoutCanvas::Text)
    y = ->(label) { items.find { |item| item.text == label }.y }

    assert_equal y.call('SURVIVAL REQUIREMENT'), y.call('TAINTS')
    assert_equal y.call('TAINTS'), y.call('COMPOSITION')
  end

  test 'hydrographics' do
    all = texts

    assert_equal '6 — 62%', value_after('HYDROGRAPHICS', all)
    assert_equal 'Water', value_after('LIQUID', all)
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

    assert_equal '10', value_after('BIOMASS', all)
    assert_equal '9', value_after('COMPATIBILITY', all)
    assert_match(/\A7 — /, value_after('RESOURCES', all))
    assert_match(/\A7 — /, value_after('HABITABILITY', all))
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
