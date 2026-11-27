require 'test_helper'

class StarSystemClassIiSurveyFormTest < ActiveSupport::TestCase
  include SurveyFooterAssertions

  def footer_page = form

  setup do
    @campaign = campaigns(:one)
    @system = StarSystem.create!(name: 'Zed', parsec: parsecs(:one),
                                 player_notes: 'Port authority advises caution',
                                 referee_notes: 'The ruins are a trap')
    @primary = Star.create!(star_system: @system, stellar_type: 'G', stellar_subtype: 7, stellar_class: 'V', mass: 0.929,
                            temperature: 5440, diameter: 0.967, age: 6.3, hzco: 3.3, minimum_allowable_orbit: 0.61)
    @companion = Star.create!(star_system: @system, orbiting: @primary, stellar_type: 'G', stellar_subtype: 8,
                              stellar_class: 'V', mass: 0.907, orbit: 0.09, au: 0.036, eccentricity: 0.11, period: 1.841)
    @primary.update!(companion: @companion)
    @secondary = Star.create!(star_system: @system, orbiting: @primary, stellar_type: 'K', stellar_subtype: 8,
                              stellar_class: 'V', mass: 0.626, orbit: 6.1, au: 5.68, eccentricity: 0.08, period: 3150.0,
                              hzco: 0.92, minimum_allowable_orbit: 0.02)
    @giant = GasGiant.create!(star_system: @system, orbiting: @primary, orbit: 3.5, eccentricity: 0.002, mass: 800.0,
                              diameter: 12_742.0 * 12, period: 400.0, inclination: 0, axial_tilt: 0, code: 'GL')
    @planet = TerrestrialPlanet.new(star_system: @system, orbiting: @primary, orbit: 1.0, eccentricity: 0.2, size_code: 'B',
                                    period: 68.0)
    @planet.save!(validate: false)
    @belt = PlanetoidBelt.new(star_system: @system, orbiting: @primary, orbit: 2.7, eccentricity: 0.1, period: 234.0)
    @belt.save!(validate: false)
    OrbitSequenceAssigner.new(@system).assign!
  end

  def form = StarSystemClassIiSurveyForm.new(@system.reload, @campaign)

  def texts = form.items.grep(HandoutCanvas::Text).map(&:text)

  def object_rows = SurveyObjectRows.new(@system.reload).rows

  test 'has the form title and number, and a filename that names the form' do
    assert_includes texts, 'CAMPAIGN ONE // IISS CLASS II/III SURVEY'
    assert_includes texts, 'FORM 0421D-II.III'
    assert_equal 'zed-class-ii-iii-survey.pdf', form.filename
  end

  test 'is a landscape page whose size follows the campaign setting' do
    assert_equal [279.4, 215.9], [form.width, form.height]

    @campaign.handout_paper_size = 'a4'
    assert_equal [297.0, 210.0], [form.width, form.height]
  end

  test 'the system schematic runs across the top, above the tables' do
    page = form
    schematic = page.items.grep(HandoutCanvas::Subway).first
    stars_heading = page.items.grep(HandoutCanvas::Text).find { |item| item.text == 'STARS' }

    assert schematic, 'expected the system schematic'
    assert_equal StarSystemClassIiSurveyForm::MARGIN, schematic.x
    assert_in_delta page.width - (2 * StarSystemClassIiSurveyForm::MARGIN), schematic.width, 0.001
    assert_operator schematic.y + schematic.height, :<=, stars_heading.y
  end

  test 'the stars are in the left column and the objects in the right' do
    items = form.items.grep(HandoutCanvas::Text)
    stars = items.find { |item| item.text == 'STARS' }
    objects = items.find { |item| item.text == 'OBJECTS' }

    assert_equal stars.y, objects.y
    assert_operator objects.x, :>=, form.width / 2
    assert_operator items.find { |item| item.text == 'Aab I' }.x, :>=, objects.x
    assert_operator items.find { |item| item.text == 'G7 V' }.x, :<, objects.x
  end

  test 'shows the world counts and the class III status' do
    @system.update!(gas_giant_count: 4, belt_count: 2, terrestrial_count: 12)

    all = texts

    assert_includes all, 'PLANETOID BELTS'
    assert_includes all, 'CLASS III STATUS'
    assert_equal %w[4 2 12], all.values_at(*['GAS GIANTS', 'PLANETOID BELTS', 'TERRESTRIALS'].map { |label| all.index(label) + 1 })
  end

  test 'the stars table has MAO and the pair\'s zone is on its composite row' do
    rows = SurveyStarRows.new(@system.reload, pair_zone_on_composite: true).rows
    by_component = rows.index_by(&:component)

    assert_includes texts, 'MAO'
    assert_equal '—', by_component['Aa'].hzco
    assert_equal '—', by_component['Ab'].mao
    assert_equal '3.3', by_component['Aab (A)'].hzco
    assert_equal '0.61', by_component['Aab (A)'].mao
    assert_equal '0.92', by_component['B'].hzco
    assert_equal '0.02', by_component['B'].mao
  end

  test 'a star keeps its own zone on the class 0/I rows' do
    rows = SurveyStarRows.new(@system.reload).rows.index_by(&:component)

    assert_equal '3.3', rows['Aa'].hzco
  end

  test 'objects are listed nearest the primary first, with what they orbit' do
    rows = object_rows

    assert_equal ['Aab', 'Aab', 'Aab'], rows.map(&:primary)
    assert_equal ['1', '2.7', '3.5'], rows.map(&:orbit)
  end

  test 'a gas giant shows its class, size and mass' do
    giant = object_rows.find { |row| row.object == @giant.reload.orbit_sequence }

    assert_equal 'GLC', giant.sah
    assert_includes giant.notes, '800⊕'
  end

  test 'a belt has no eccentricity and an SAH of 000' do
    belt = object_rows.find { |row| row.object == @belt.reload.orbit_sequence }

    assert_equal '000', belt.sah
    assert_equal 'n/a', belt.eccentricity
  end

  test 'a world shows its size with unknown atmosphere and hydrographics' do
    world = object_rows.find { |row| row.object == @planet.reload.orbit_sequence }

    assert_equal 'B??', world.sah
    assert_equal '0', world.sub
  end

  test 'a world with a UWP shows all of it' do
    @planet.update_columns(uwp: 'XBA7000-0')

    assert_equal 'XBA7000-0', object_rows.find { |row| row.object == @planet.reload.orbit_sequence }.sah
  end

  test 'a world in the habitable zone is marked HZ' do
    @planet.update_columns(effective_hzco_deviation: -0.8)
    @giant.update_columns(effective_hzco_deviation: 0.1)
    @system.reload
    @planet.reload
    @giant.reload
    rows = object_rows.index_by(&:object)

    assert_includes rows[@planet.orbit_sequence].notes, 'HZ'
    assert_not_includes rows[@giant.orbit_sequence].notes, 'HZ'

    @planet.update_columns(effective_hzco_deviation: -1.2)
    assert_not_includes object_rows.find { |row| row.object == @planet.orbit_sequence }.notes, 'HZ'
  end

  test 'moons are counted, rings noted, and populated moons get a row of their own' do
    moon = Moon.new(star_system: @system, orbiting: @planet, orbit: 3, size_code: '6', eccentricity: 0.01)
    moon.save!(validate: false)
    Moon.new(star_system: @system, orbiting: @planet, orbit: 9, size_code: 'S', eccentricity: 0.01).save!(validate: false)
    Ring.new(star_system: @system, orbiting: @planet, orbit: 1.5, span: 0.5).save!(validate: false)
    @system.update!(main_world: moon)
    OrbitSequenceAssigner.new(@system).assign!

    rows = object_rows
    world = rows.find { |row| row.object == @planet.reload.orbit_sequence }
    moon_row = rows.last

    assert_equal '2', world.sub
    assert_equal 'R01', world.notes.split(', ').first
    assert_equal '6??*', world.notes.split(', ')[1]
    assert_equal 'S', world.notes.split(', ').last
    assert_equal "#{world.object} a", moon_row.object
    assert_equal world.object, moon_row.primary
    assert_equal '—', moon_row.orbit
  end

  test 'a long list of objects fits the page and says how many are left out' do
    80.times do |index|
      TerrestrialPlanet.new(star_system: @system, orbiting: @primary, orbit: 4 + (index * 0.1), eccentricity: 0.1,
                            size_code: '4', period: 100.0).save!(validate: false)
    end

    page = form
    bottom = page.items.grep(HandoutCanvas::Rect).map { |r| r.y + r.height }.max

    assert_operator bottom, :<=, page.height - StarSystemSurveyForm::MARGIN + 0.01
    assert(texts.any? { |text| text.match?(/\A\d+ more objects not shown\z/) })
  end

  test 'the port briefing holds the player notes and never the referee notes' do
    all = texts

    assert_includes all, 'PORT BRIEFING'
    assert_not_includes all, 'COMMENTS'
    assert_includes all, 'Port authority advises caution'
    assert_not(all.any? { |text| text.include?('ruins') })
  end

  test 'is for the players, so the footer does not say referee copy' do
    all = texts

    assert_not_includes all, 'REFEREE COPY'
    assert_not_includes all, 'FIELD RECORD'
  end

  test 'there is no port briefing without player notes, even with referee notes' do
    @system.update!(player_notes: nil)

    assert_not_includes texts, 'PORT BRIEFING'
  end
end
