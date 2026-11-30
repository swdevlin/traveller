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

  # The text on `page`, or on every page.
  def texts(page = nil) = (page ? [page] : form.pages).flat_map { |each| each.items.grep(HandoutCanvas::Text).map(&:text) }

  def texts_items = form.pages.first.items.grep(HandoutCanvas::Text)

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

  test 'has no size section, as a belt\'s size is always 0' do
    assert_not_includes texts, 'SIZE'
  end

  test 'atmosphere and hydrographics just say none, with none of their other fields' do
    @belt.atmosphere = { 'code' => 0, 'bar' => 0 }
    @belt.hydrographics = { 'code' => 0 }
    @belt.save!(validate: false)
    all = texts

    %w[ATMOSPHERE HYDROGRAPHICS].each { |heading| assert_equal 'None', all[all.index(heading) + 2], heading }
    ['TYPE', 'PRESSURE (BAR)', 'SURVIVAL REQUIREMENT', 'TAINTS', 'COVERAGE'].each do |label|
      assert_not_includes all, label
    end
  end

  test 'the sections of the UWP the belt has nothing for are shown, saying none with no label' do
    all = texts

    ['STARPORT', 'POPULATION', 'GOVERNMENT', 'LAW LEVEL', 'TECH LEVEL'].each do |heading|
      section = all.index(heading)

      assert section, heading
      # The heading, then its readout code from the UWP, then None.
      assert_equal 'None', all[section + 2], heading
      assert_equal 1, all.count(heading), "#{heading} is not repeated as a label"
    end
  end

  test 'has the sections of the UWP, as on the world survey, before the orbit' do
    tech_levels(:two).update!(descriptor: 'Pre-Industrial', short_description: 'Bronze and iron.')
    @belt.update_columns(uwp: 'B000522-2')
    @belt.starport_code = 'B'
    @belt.population = { 'code' => 5, 'censusPopulation' => 310_000 }
    @belt.government = { 'code' => 2 }
    @belt.law_level = { 'code' => 2 }
    @belt.tech_level = { 'code' => 2 }
    @belt.save!(validate: false)
    all = texts

    %w[STARPORT POPULATION GOVERNMENT LAW\ LEVEL TECH\ LEVEL].each do |heading|
      assert_includes all, heading
      assert_operator all.index(heading), :<, all.index('ORBIT')
    end
  end

  test 'a belt, which has no diameter, has no jump shadow section' do
    assert_not_includes texts, 'JUMP SHADOW'
  end

  # The pie's wedges, not the dots its leaders start from.
  def wedges = form.pages.first.items.grep(HandoutCanvas::Wedge).select { |wedge| wedge.radius > 1 }

  def leaders = form.pages.first.items.grep(HandoutCanvas::Polyline)

  test 'the composition is a pie with each wedge labelled with its type of planetoid and share' do
    all = texts

    ['Metallic 15%', 'Stony 60%', 'Carbonaceous 20%', 'Other 5%'].each { |label| assert_includes all, label }
    assert_not_includes all, 'BULK'
    assert_not_includes all, 'M-TYPE (%)'
    assert_equal [54.0, 216.0, 72.0, 18.0], wedges.map { |wedge| wedge.sweep.round(3) }
    assert_equal [0.0, 54.0, 270.0, 342.0], wedges.map { |wedge| wedge.start.round(3) }
    assert_equal 4, wedges.map(&:fill).uniq.size
  end

  test 'each label has a leader from the edge of its wedge, the labels on the side of the pie their wedges face' do
    centre_x = wedges.first.x
    labels = texts_items.select { |item| item.text.end_with?('%') }

    assert_equal 4, leaders.size
    leaders.each do |leader|
      start = leader.points.first
      assert_in_delta 10.0, Math.hypot(start.first - centre_x, start.last - wedges.first.y), 0.01
    end
    # Metallic and Stony are on the right of the pie, Carbonaceous and Other on the left.
    assert_equal %w[Metallic Stony], labels.select { |item| item.x > centre_x }.map { |item| item.text.split.first }
    assert_equal %w[Carbonaceous Other], labels.select { |item| item.x < centre_x }.map { |item| item.text.split.first }
  end

  test 'labels on the same side are kept a row apart' do
    @belt.update_columns(data: @belt.data.merge('m_type' => 2, 's_type' => 3, 'c_type' => 90, 'o_type' => 5))
    right = texts_items.select { |item| item.text.end_with?('%') && item.x > wedges.first.x }.map(&:y).sort

    assert_equal 2, right.size
    assert_operator right.last - right.first, :>=, 4.2 - 0.01
  end

  test 'a type the belt has none of has no wedge and no label' do
    @belt.update_columns(data: @belt.data.merge('o_type' => 0, 's_type' => 65))

    assert_equal 3, wedges.size
    assert_equal 3, leaders.size
    assert_not(texts.any? { |text| text.start_with?('Other ') })
  end

  test 'a belt of one type is a whole disc' do
    @belt.update_columns(data: @belt.data.merge('m_type' => 100, 's_type' => 0, 'c_type' => 0, 'o_type' => 0))

    assert_equal [true], wedges.map(&:full_circle?)
  end

  test 'a belt with no composition recorded has no pie' do
    @belt.update_columns(data: @belt.data.except('m_type', 's_type', 'c_type', 'o_type'))

    assert_empty wedges
    assert_includes texts, 'COMPOSITION', 'the resource rating is still shown'
  end

  def count_line(all = texts) = all.find { |text| text.start_with?('TOTAL PLANETOIDS: ') }

  test 'counts the planetoids in all, then of size 1 or larger, then of size S, on the major bodies heading line' do
    all = texts

    assert_includes all, 'MAJOR BODIES'
    assert_equal 'TOTAL PLANETOIDS: 3  ·  SIZE 1+: 1  ·  SIZE S: 2', count_line(all)
    assert_not_includes all, 'PLANETOIDS'
  end

  test 'a belt with no planetoids has no counts and no table' do
    Planetoid.where(star_system: @system).delete_all
    all = texts

    assert_nil count_line(all)
    assert_not_includes all, 'MAJOR BODIES'
  end

  test 'every size above S is counted in the size 1 or larger figure' do
    add_planetoid('3', 4000.0, 2.9)

    assert_equal 'TOTAL PLANETOIDS: 4  ·  SIZE 1+: 2  ·  SIZE S: 2', count_line
  end

  test 'a size 0 planetoid is counted on its own after size S' do
    add_planetoid('0', 100.0, 2.95)

    assert_equal 'TOTAL PLANETOIDS: 4  ·  SIZE 1+: 1  ·  SIZE S: 2  ·  SIZE 0: 1', count_line
  end

  test 'the resource rating is in the composition section, in words without its code' do
    all = texts

    assert_equal ApplicationController.helpers.resource_rating_description(11), value_after('RESOURCES', all)
    assert_operator all.index('COMPOSITION'), :<, all.index('RESOURCES')
  end

  test 'the orbit is led by the star' do
    all = texts

    assert_equal 'G7 V', value_after('STAR', all)
    assert_operator all.index('STAR'), :<, all.index('ORBIT#')
  end

  test 'the major bodies table has units in its headings and the period last' do
    all = texts

    %w[DIAMETER\ (KM) DENSITY\ (⊕) MASS\ (⊕)].each { |heading| assert_includes all, heading }
    assert_operator all.index('MASS (⊕)'), :<, all.index('PERIOD')
    assert_equal 1, all.count('ORBIT#'), 'only the orbit section has an orbit number, not the table'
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
    assert_equal "1#{SurveyPlanetoidRows::UNIT_SPACE}y", row.period
    assert_equal '0.8', row.density
    assert_equal '0.0002', row.mass
  end

  test 'major cities are listed above the planetoids' do
    @belt.cities.create!(name: 'Ceres Hab', population: 75_000, city_type: 'Ss')
    all = texts

    assert_includes all, 'TOTAL CITIES: 1'
    assert_equal 'Space, spin', value_after('Ceres Hab', all)
    assert_operator all.index('MAJOR CITIES'), :<, all.index('MAJOR BODIES')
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
    page = form.pages.last
    bottom = page.items.grep(HandoutCanvas::Rect).map { |rect| rect.y + rect.height }.max

    assert_operator bottom, :<=, page.height - PlanetoidBeltSurveyForm::MARGIN + 0.01
    assert(texts(page).any? { |text| text.match?(/\A\+ \d+ more\z/) })
    assert(count_line(texts(page)).start_with?('TOTAL PLANETOIDS: 83  ·  '))
    assert_includes texts(page), '1,600', 'the largest planetoid is always listed'
  end
end
