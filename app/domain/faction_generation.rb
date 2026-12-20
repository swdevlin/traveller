# frozen_string_literal: true

# Asks the generator for the factions of a world that already exists, and saves them. Used for a balkanised world that has
# none: one made before they were generated, imported from elsewhere, or given Government 7 by hand. Its cities are
# placed in nations, and the structure and authority of its government, which now belong to each faction, are cleared.
class FactionGeneration
  def initialize(world, generator_service, campaign:)
    @world = world
    @generator_service = generator_service
    @campaign = campaign
  end

  # A GeneratorService::Result. Network errors propagate, as they do from GeneratorService#starport_capacity.
  def call
    missing = missing_fields
    if missing.any?
      return GeneratorService::Result.new(errors: ["Record the world’s #{missing.to_sentence} before generating factions"])
    end

    cities = @world.cities.order(:id).to_a
    result = @generator_service.generate_factions(
      planet: planet(cities), allowCaptiveGovernment: @campaign.allow_captive_government?
    )
    return result unless result.success?

    Faction.transaction do
      FactionImporter.new(@world.id, city_ids: cities.map(&:id), language: @world.effective_language(@campaign))
                     .replace!(result.value['balkanisation'])
      @world.government = { 'code' => Government::BALKANISED }
      @world.save!
      @world.touch
    end
    result
  end

  private

  def missing_fields
    {
      'starport' => @world.starport_code,
      'size' => size,
      'atmosphere' => @world.atmosphere_code,
      'hydrographics' => @world.hydrographics_code,
      'census population' => @world.census_population.to_i.positive? || nil,
      'population concentration rating' => @world.population_concentration_rating,
      'law level' => @world.law_level_code,
      'tech level' => @world.tech_level_code
    }.select { |_, value| value.blank? }.keys
  end

  def planet(cities)
    data = @world.data || {}
    {
      'size' => size,
      'starPort' => @world.starport_code,
      'atmosphere' => { 'code' => @world.atmosphere_code },
      'hydrographics' => { 'code' => @world.hydrographics_code },
      'gravity' => data['gravity'],
      'meanTemperature' => data['temperature'],
      'habitabilityRating' => data['habitability_rating'],
      'nativeSophont' => data['native_sophont'],
      'population' => (data['population'] || {}).merge('majorCityPopulations' => cities.map(&:population)),
      'government' => { 'code' => @world.government_code },
      'lawLevel' => data['law_level'],
      'techLevel' => { 'code' => @world.tech_level_code },
      'economics' => data['economics']
    }.compact
  end

  def size
    code = @world.is_a?(PlanetoidBelt) ? '0' : @world.size_code.to_s
    code == 'S' ? code : HexDigit::HEX_DIGITS.index(code)
  end
end
