require 'test_helper'

class PlanetoidBeltSurveyFormTest < ActiveSupport::TestCase
  include SurveyFooterAssertions

  def footer_page = form.pages.first

  setup do
    @campaign = campaigns(:one)
    @system = StarSystem.create!(name: 'Zed', parsec: parsecs(:one))
    @star = Star.create!(star_system: @system, stellar_type: 'G', stellar_subtype: 7, stellar_class: 'V', mass: 0.929,
                         temperature: 5440, diameter: 0.967, age: 6.336)
    @belt = PlanetoidBelt.new(star_system: @system, orbiting: @star, name: 'Zed Belt', orbit: 2.7, au: 0.91,
                              eccentricity: 0.1, inclination: 0, period: 400.0, span: 0.3, bulk: 5, m_type: 15,
                              s_type: 60, c_type: 20, o_type: 5, resource_rating: 11, uwp: 'X000000-0',
                              player_notes: 'Prospectors are active here', referee_notes: 'A hidden base')
    @belt.save!(validate: false)
    @small = add_planetoid('S', 400.0, 2.6)
    @medium = add_planetoid('1', 1600.0, 2.8)
    @small_two = add_planetoid('S', 650.0, 2.7)
    OrbitSequenceAssigner.new(@system).assign!
  end

  def add_planetoid(size, diameter, orbit, renumber: true)
    Planetoid.new(star_system: @system, orbiting: @star, orbit: orbit, au: orbit / 3.0, eccentricity: 0.05, size_code: size,
                  diameter: diameter, density: 0.8, mass: 0.0002, period: 380.0)
             .tap do |planetoid|
      planetoid.planetoid_belt_id = @belt.id
      planetoid.skip_import_callbacks = !renumber
      planetoid.save!(validate: false)
    end
  end

  def form = PlanetoidBeltSurveyForm.new(@belt.reload, @campaign)

  def texts(page = form.pages.first) = page.items.grep(HandoutCanvas::Text).map(&:text)

  def value_after(label, all = texts) = all[all.index(label) + 1]

  test 'has the belt form title and number, and its name' do
    all = texts

    assert_includes all, 'FORM 0407K-IV PART P.B'
    assert_includes all, 'ZED BELT'
    assert_includes all, 'X000000-0'
    assert_equal 'zed-belt-class-iv-belt-survey.pdf', form.filename
  end

  test 'is a single page with no map' do
    assert_equal 1, form.pages.size
    assert_empty form.pages.first.items.grep(HandoutCanvas::Image)
    assert_not_includes texts, 'SURFACE MAP'
  end

  test 'orbit' do
    all = texts

    assert_equal '2.7', value_after('ORBIT#', all)
    assert_equal '0.91', value_after('AVERAGE AU', all)
    assert_equal '0.3', value_after('SPAN (ORBITS)', all)
    assert_equal '1.095y', value_after('AVERAGE PERIOD', all)
  end

  test 'a belt, which has no diameter, has no jump shadow section' do
    assert_not_includes texts, 'JUMP SHADOW'
  end

  test 'composition and bulk' do
    all = texts

    assert_equal '15', value_after('M-TYPE (%)', all)
    assert_equal '60', value_after('S-TYPE (%)', all)
    assert_equal '20', value_after('C-TYPE (%)', all)
    assert_equal '5', value_after('OTHER (%)', all)
    assert_equal '5', value_after('BULK', all)
  end

  test 'counts the planetoids in all, then of size 1 or larger, then of size S' do
    all = texts

    assert_equal ['TOTAL PLANETOIDS', 'SIZE 1+', 'SIZE S'], all.grep(/\A(TOTAL PLANETOIDS|SIZE )/)
    assert_equal '3', value_after('TOTAL PLANETOIDS', all)
    assert_equal '1', value_after('SIZE 1+', all)
    assert_equal '2', value_after('SIZE S', all)
  end

  test 'a belt with no planetoids shows none of each count and no table' do
    Planetoid.where(star_system: @system).delete_all
    all = texts

    assert_equal '0', value_after('TOTAL PLANETOIDS', all)
    assert_equal '0', value_after('SIZE 1+', all)
    assert_equal '0', value_after('SIZE S', all)
    assert_not_includes all, 'MAJOR BODIES'
  end

  test 'every size above S is counted in the size 1 or larger figure' do
    add_planetoid('3', 4000.0, 2.9)

    assert_equal '2', value_after('SIZE 1+')
    assert_equal '4', value_after('TOTAL PLANETOIDS')
  end

  test 'a size 0 planetoid is counted on its own after size S' do
    add_planetoid('0', 100.0, 2.95)
    all = texts

    assert_equal ['TOTAL PLANETOIDS', 'SIZE 1+', 'SIZE S', 'SIZE 0'], all.grep(/\A(TOTAL PLANETOIDS|SIZE )/)
    assert_equal '1', value_after('SIZE 0', all)
  end

  test 'resources' do
    assert_match(/\A11 — /, value_after('RATING'))
  end

  test 'major bodies are listed in order of their distance from the star' do
    rows = SurveyPlanetoidRows.new(@belt.reload).rows

    assert_equal %w[400 650 1,600], rows.map(&:diameter)
    assert_equal [@small, @small_two, @medium].map { |planetoid| planetoid.reload.orbit_sequence }, rows.map(&:object)
  end

  test 'when only some fit, the largest sizes are chosen first and still listed in order of distance' do
    add_planetoid('S', 500.0, 9.0)
    chosen = SurveyPlanetoidRows.new(@belt.reload).largest(3)

    assert_equal %w[400 650 1,600], chosen.map(&:diameter)
  end

  test 'within a size the nearest the star are chosen first' do
    add_planetoid('S', 500.0, 9.0)
    add_planetoid('S', 450.0, 1.0)
    chosen = SurveyPlanetoidRows.new(@belt.reload).largest(3)

    assert_equal %w[450 400 1,600], chosen.map(&:diameter)
  end

  test 'a larger size is chosen before a smaller one however far from the star' do
    add_planetoid('3', 4000.0, 9.0)
    chosen = SurveyPlanetoidRows.new(@belt.reload).largest(2)

    assert_equal %w[1,600 4,000], chosen.map(&:diameter)
  end

  test 'each row has the planetoid\'s orbit, eccentricity, period, density and mass' do
    row = SurveyPlanetoidRows.new(@belt.reload).rows.last

    assert_equal '2.8', row.orbit
    assert_equal '0.05', row.eccentricity
    assert_equal '1.04y', row.period
    assert_equal '0.8', row.density
    assert_equal '0.0002', row.mass
  end

  test 'the port briefing holds the player notes and never the referee notes' do
    all = texts

    assert_includes all, 'PORT BRIEFING'
    assert_includes all, 'Prospectors are active here'
    assert_not(all.any? { |text| text.include?('hidden base') })
    assert_not_includes all, 'REFEREE COPY'
  end

  test 'a long list of planetoids fits the page and says how many are left out' do
    80.times { |index| add_planetoid('S', 400.0 + index, 3.0 + (index / 100.0), renumber: false) }
    page = form.pages.first
    bottom = page.items.grep(HandoutCanvas::Rect).map { |rect| rect.y + rect.height }.max

    assert_operator bottom, :<=, page.height - PlanetoidBeltSurveyForm::MARGIN + 0.01
    assert(texts(page).any? { |text| text.match?(/\A\+ \d+ more\z/) })
    assert_equal '83', value_after('TOTAL PLANETOIDS', texts(page))
    assert_includes texts(page), '1,600', 'the largest planetoid is always listed'
  end
end
