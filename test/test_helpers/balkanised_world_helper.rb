# A balkanised world, and the generator's payload for one: two factions, the second hosting the starport.
module BalkanisedWorldHelper
  CITY_POPULATIONS = [520_000, 310_000, 150_000].freeze

  def balkanise(world = stellar_objects(:two))
    world.data = (world.data || {}).merge(
      'starport_code' => 'B',
      'atmosphere' => { 'code' => 6 }, 'hydrographics' => { 'code' => 5 },
      'population' => { 'code' => 6, 'censusPopulation' => 2_000_000, 'concentrationRating' => 5 },
      'government' => { 'code' => 7 },
      'law_level' => { 'code' => 9, 'weaponsAndArmour' => 9 },
      'tech_level' => { 'code' => 12, 'energy' => 12 }
    )
    # not every fixture has what a world needs to save
    world.size_code ||= '5'
    world.orbit ||= 3
    world.save!
    world
  end

  def balkanisation_payload(nations_in_first: 2)
    {
      'worldDiversity' => 9, 'starportNation' => 'II.I',
      'factions' => [
        faction_payload('I', population: 1_200_000, government: 11, law: 4, tech: 10, nations: (1..nations_in_first).map do |n|
          nation_payload("I.#{RomanNumeral.convert(n)}", population: 1_200_000 / nations_in_first, cities: n == 1 ? [1, 2] : [])
        end),
        faction_payload('II', population: 800_000, government: 2, law: 9, tech: 12,
                              nations: [nation_payload('II.I', population: 800_000, cities: [0])])
      ],
      'relationships' => [{ 'factions' => %w[I II], 'code' => 6 }]
    }
  end

  def import_factions(world, **options)
    payload = balkanisation_payload(**options)
    FactionImporter.new(world.id, city_ids: world.cities.largest_first.ids).replace!(payload)
    world.reload
  end

  def bloc(world, position) = world.factions.blocs.find_by!(position: position)

  private

  def faction_payload(designation, population:, government:, law:, tech:, nations:)
    {
      'designation' => designation, 'strength' => 'G', 'population' => population,
      'government' => { 'code' => government, 'centralisation' => 'U', 'authority' => 'E',
                        'structure' => { 'executive' => 'R', 'legislative' => 'S', 'judicial' => 'M' } },
      'lawLevel' => { 'code' => law, 'weaponsAndArmour' => law },
      'techLevel' => { 'code' => tech, 'lowCommonTechLevel' => tech - 2, 'landTransport' => tech, 'spaceTransport' => -1 },
      'culture' => { 'diversity' => 5 },
      'economics' => { 'perCapitaGWP' => 4000.5, 'totalGWP' => 8_000_000, 'inequalityRating' => 47, 'developmentScore' => 2.5 },
      'nations' => nations
    }
  end

  def nation_payload(designation, population:, cities:)
    { 'designation' => designation, 'population' => population, 'majorCityIndexes' => cities,
      'highCommonTechLevel' => 9, 'lowCommonTechLevel' => 7, 'perCapitaGWP' => 3900, 'developmentScore' => 2.1 }
  end
end
