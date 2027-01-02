require 'test_helper'

class GasGiantSurveyFormTest < ActiveSupport::TestCase
  include SurveyFooterAssertions

  def footer_page = form.pages.first

  setup do
    @campaign = campaigns(:one)
    @system = StarSystem.create!(name: 'Zed', parsec: parsecs(:one))
    @star = Star.create!(star_system: @system, stellar_type: 'G', stellar_subtype: 7, stellar_class: 'V', mass: 0.929,
                         temperature: 5440, diameter: 0.967, age: 6.336)
    @giant = GasGiant.new(star_system: @system, orbiting: @star, name: 'Zed Giant', orbit: 5.2, au: 5.2,
                          eccentricity: 0.05, inclination: 1.0, period: 5000.0, diameter: 12_742.0 * 12,
                          mass: 800.0, code: 'GL', rotation: 10.0, axial_tilt: 3.1,
                          player_notes: 'Skimmers refuel here', referee_notes: 'A hidden base')
    @giant.save!(validate: false)
    @large = add_moon('5', 3000.0, 20.0)
    @small = add_moon('S', 500.0, 10.0)
    @small_far = add_moon('S', 450.0, 40.0)
    @tiny = add_moon('0', 100.0, 5.0)
    OrbitSequenceAssigner.new(@system).assign!
    # Otherwise it still counts its orbit as just changed, and each body added below renumbers the whole system.
    @giant.reload
  end

  def add_moon(size, diameter, orbit, renumber: false)
    Moon.new(star_system: @system, orbiting: @giant, orbit: orbit, eccentricity: 0.01, size_code: size, diameter: diameter)
        .tap do |moon|
      moon.skip_import_callbacks = !renumber
      moon.save!(validate: false)
    end
  end

  def form = GasGiantSurveyForm.new(@giant.reload, @campaign)

  def texts(page = form.pages.first) = page.items.grep(HandoutCanvas::Text).map(&:text)

  def value_after(label, all = texts) = all[all.index(label) + 1]

  test 'has the form title, the gas giant, and its form number in the footer' do
    page = form.pages.first
    all = texts
    number = page.items.grep(HandoutCanvas::Text).find { |item| item.text == 'FORM 0407F-IV PART G' }

    assert_includes all, 'CAMPAIGN ONE // IISS CLASS IV SURVEY · GAS GIANT'
    assert_includes all, 'ZED GIANT'
    assert_not_includes all, 'FIELD RECORD'
    assert_equal 'end', number.anchor
    assert_equal 'zed-giant-class-iv-gas-giant-survey.pdf', form.filename
  end

  test 'the title block has only the sector and hex address under the name, and no class at the right' do
    parsec = @system.parsec

    assert_includes texts, [parsec.sector.name, parsec.hex_code].join(' · ')
    assert_not_includes texts, 'CLASS GLC'
    assert_equal 1, texts.count('CLASS'), 'the class is only in the size section'
  end

  test 'the star is in the orbit section, with no row of system fields under the title' do
    all = texts

    assert_equal 'G7 V', value_after('STAR', all)
    assert_operator all.index('ORBIT'), :<, all.index('STAR')
    %w[PRIMARY\ OBJECT(S) SYSTEM\ AGE\ (GYR) TRAVEL\ ZONE].each { |label| assert_not_includes all, label }

    @star.update!(name: 'Wolfgang Amadeus Mozart')
    assert_equal 'Wolfgang Amade... (G7 V)', value_after('STAR')
  end

  test 'the jump shadow is under the rotation' do
    items = form.pages.first.items.grep(HandoutCanvas::Text)
    y_of = ->(label) { items.find { |item| item.text == label }.y }

    assert_operator y_of.call('JUMP SHADOW'), :>, y_of.call('ROTATION')
    assert_equal items.find { |item| item.text == 'ROTATION' }.x, items.find { |item| item.text == 'JUMP SHADOW' }.x
  end

  test 'a diagram of the moons is drawn beside the properties, with no heading, and the moons section is below it' do
    page = form.pages.first
    diagram = page.items.grep(HandoutCanvas::Image).sole
    texts = page.items.grep(HandoutCanvas::Text)
    table = texts.find { |item| item.text == 'MOONS' }

    assert_operator diagram.x, :>, page.width / 2 - 10, 'in the right column'
    assert_operator diagram.y + diagram.height, :<=, table.y
    assert_not(texts.any? { |item| ['MOON ORBITS', 'MOON COUNT'].include?(item.text) })
  end

  test 'the moon counts are on the moons heading line' do
    texts = form.pages.first.items.grep(HandoutCanvas::Text)
    heading = texts.find { |item| item.text == 'MOONS' }
    counts = texts.find { |item| item.text.start_with?('TOTAL MOONS: ') }

    assert_equal heading.y, counts.y
    assert_includes texts.map(&:text), 'MOON'
  end

  test 'the eccentricities are set flush right under their heading' do
    @small.update!(eccentricity: 0.0009)
    items = form.pages.first.items.grep(HandoutCanvas::Text)
    heading = items.find { |item| item.text == 'ECC' }

    %w[0.01 0.0009].each do |value|
      item = items.find { |text| text.text == value }

      assert_equal 'end', item.anchor
      assert_in_delta heading.x, item.x, 0.001
    end
  end

  test 'the moons table headings give their units' do
    texts = form.pages.first.items.grep(HandoutCanvas::Text).map(&:text)

    ['ORBIT (KM)', 'DIAMETER (KM)', 'DENSITY (⊕)', 'MASS (⊕)', 'PERIOD', 'SIZE (°)'].each do |heading|
      assert_includes texts, heading
    end
  end

  test 'the moon orbit image is of the significant moons and rings, and is not made when there are none' do
    assert_not_nil MoonOrbitImage.for(@giant.reload)

    @large.destroy!
    assert_nil MoonOrbitImage.for(@giant.reload)
  end

  test 'a trimmed moon orbit image drops the empty side of the canvas left by an eccentric orbit' do
    # A moon with no position is drawn at a bearing taken from its id, and a diagonal orbit trims to nearly a square.
    # Placing the moon at periapsis on the x axis lays its orbit along the width of the canvas.
    eccentricity = 0.7
    @small_far.update_columns(eccentricity: eccentricity, orbit_x: @small_far.distance_km * (1 - eccentricity), orbit_y: 0.0)

    _, square = MoonOrbitImage.for(@giant.reload, significant_only: false)
    _, trimmed = MoonOrbitImage.for(@giant, significant_only: false, trim: true)

    assert_in_delta 1.0, square, 0.001
    assert_operator trimmed, :>, 1.2
  end

  test 'is a single page with no map, and no world sections' do
    all = texts

    assert_equal 1, form.pages.size
    %w[ATMOSPHERE HYDROGRAPHICS LIFE TEMPERATURE SURFACE\ MAP].each { |section| assert_not_includes all, section }
  end

  test 'size, orbit and rotation' do
    all = texts

    assert_operator all.index('SIZE'), :<, all.index('ORBIT')
    assert_equal '5.2', value_after('ORBIT#', all)
    assert_equal '13.689y', value_after('PERIOD', all)
    assert_equal 'GL — Large', value_after('CLASS', all.drop(all.index('SIZE')))
    assert_equal '152,904', value_after('DIAMETER (KM)', all)
    assert_equal '12', value_after('DIAMETER (⊕)', all)
    assert_equal '800', value_after('MASS (⊕)', all)
    assert_equal '10', value_after('SIDEREAL DAY (H)', all)
    assert_equal '3.1°', value_after('AXIAL TILT', all)
  end

  test 'jump shadow gives the distance and the times for 1G to 6G' do
    all = texts

    assert_includes all, 'JUMP SHADOW'
    assert_equal '15,290,400', value_after('DISTANCE (KM)', all)
    assert_equal %w[1G 2G 3G 4G 5G 6G], all.grep(/\A\dG\z/)
  end

  test 'counts the moons in all, of size 1 or larger, of size S and of size 0, on the heading line' do
    line = texts.find { |text| text.start_with?('TOTAL MOONS: ') }

    assert_equal 'TOTAL MOONS: 4  ·  SIZE 1+: 1  ·  SIZE S: 2  ·  SIZE 0: 1', line
  end

  test 'rings are counted when there are any' do
    assert_not(texts.any? { |text| text.include?('RINGS:') })

    Ring.new(star_system: @system, orbiting: @giant, orbit: 1.5, span: 0.5).save!(validate: false)
    assert(texts.any? { |text| text.end_with?('RINGS: 1') })
  end

  test 'moons are listed in order of their distance from the gas giant' do
    rows = SurveySubordinateRows.new(@giant.reload).rows

    assert_equal %w[100 500 3,000 450], rows.map(&:diameter)
    assert_equal [@tiny, @small, @large, @small_far].map { |moon| moon.reload.orbit_sequence }, rows.map(&:object)
    assert_includes texts, 'MOONS'
  end

  test 'when only some moons fit, the largest sizes are chosen first and still listed in order of distance' do
    chosen = SurveySubordinateRows.new(@giant.reload).largest(3)

    assert_equal %w[500 3,000 450], chosen.map(&:diameter)
  end

  test 'within a size the nearest moons are chosen first' do
    chosen = SurveySubordinateRows.new(@giant.reload).largest(2)

    assert_equal %w[500 3,000], chosen.map(&:diameter)
  end

  test 'a larger moon is chosen before a smaller one however far away' do
    far = add_moon('4', 2500.0, 90.0)

    assert_equal %w[3,000 2,500], SurveySubordinateRows.new(@giant.reload).largest(2).map(&:diameter)
    assert_includes SurveySubordinateRows.new(@giant).largest(2).map(&:object), far.reload.orbit_sequence.to_s
  end

  test 'a long list of moons fits the page, lists the largest and says how many are left out' do
    add_moon('9', 12_000.0, 300.0)
    80.times { |index| add_moon('S', 400.0 + index, 50.0 + index) }
    # Too many to fit beside the sections on page one, the moons go on page two.
    page = form.pages.last
    bottom = page.items.grep(HandoutCanvas::Rect).map { |rect| rect.y + rect.height }.max
    all = texts(page)

    assert_operator bottom, :<=, page.height - GasGiantSurveyForm::MARGIN + 0.01
    assert(all.any? { |text| text.match?(/\A\+ \d+ more\z/) })
    assert_includes all, '12,000', 'the largest moon is always listed'
    assert(all.any? { |text| text.start_with?('TOTAL MOONS: 85') })
  end

  test 'the port briefing holds the player notes and never the referee notes' do
    all = texts

    assert_includes all, 'PORT BRIEFING'
    assert_includes all, 'Skimmers refuel here'
    assert_not(all.any? { |text| text.include?('hidden base') })
    assert_not_includes all, 'REFEREE COPY'
  end
end
