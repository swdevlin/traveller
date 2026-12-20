# frozen_string_literal: true

# Replaces the factions of a world with those in the generator's `balkanisation` payload, which is nil for a world that is
# not balkanised. Rows are inserted in bulk: one world can have hundreds of nations.
class FactionImporter
  NATIONAL_CAPITAL = 'Cn'

  # `city_ids` are the world's cities in the order of population.majorCityPopulations, which the payload refers to by
  # position. Without them no city is placed in a nation. Nations are named in `language` when there is one.
  def initialize(world_id, city_ids: [], language: nil)
    @world_id = world_id
    @city_ids = city_ids
    @language = language.presence
  end

  def replace!(payload)
    Faction.transaction do
      Faction.where(stellar_object_id: @world_id).delete_all
      next if payload.blank?

      @now = Time.current
      @starport_nation = payload['starportNation']
      blocs = payload.fetch('factions')
      ids_by_designation = insert_blocs(blocs)
      blocs.each { |bloc| insert_nations(bloc['nations'], parent_id: ids_by_designation.fetch(bloc['designation'])) }
      insert_relationships(payload['relationships'], ids_by_designation)
    end
  end

  private

  def insert_blocs(blocs)
    rows = blocs.each_with_index.map do |bloc, i|
      row(bloc, position: i + 1, parent_id: nil, data: bloc_data(bloc)).merge(strength: bloc['strength'])
    end
    blocs.pluck('designation').zip(insert(rows)).to_h
  end

  def insert_nations(nations, parent_id:)
    return if nations.blank?

    rows = nations.each_with_index.map do |nation, i|
      row(nation, position: i + 1, parent_id: parent_id, data: nation_data(nation))
        .merge(name: generate_name, starport_host: nation['designation'] == @starport_nation)
    end
    place_cities(nations, insert(rows))
  end

  def insert_relationships(relationships, ids_by_designation)
    rows = Array(relationships).map do |relationship|
      a, b = relationship['factions'].map { |designation| ids_by_designation.fetch(designation) }.sort
      { faction_a_id: a, faction_b_id: b, code: relationship['code'], created_at: @now, updated_at: @now }
    end
    FactionRelationship.insert_all!(rows) if rows.any?
  end

  # The nation's largest city comes first, and is its capital.
  def place_cities(nations, nation_ids)
    nations.zip(nation_ids).each do |nation, nation_id|
      ids = Array(nation['majorCityIndexes']).filter_map { |index| @city_ids[index] }
      next if ids.empty?

      City.where(id: ids).update_all(faction_id: nation_id, updated_at: @now)
      City.where(id: ids.first, capital_designation: [nil, '']).update_all(capital_designation: NATIONAL_CAPITAL)
    end
  end

  def row(attributes, position:, parent_id:, data:)
    { stellar_object_id: @world_id, parent_id: parent_id, position: position, population: attributes['population'],
      data: data, created_at: @now, updated_at: @now }
  end

  def insert(rows) = Faction.insert_all!(rows, returning: %w[id]).rows.flatten

  def bloc_data(bloc)
    {
      'government' => GeneratorMappings.build_government_from_generator(bloc['government']),
      'law_level' => LegalSystem.from_hash(bloc['lawLevel'])&.to_h,
      'tech_level' => GeneratorMappings.build_tech_level_from_generator(bloc['techLevel']),
      'low_common_tech_level' => bloc.dig('techLevel', 'lowCommonTechLevel'),
      'culture' => bloc['culture'],
      'economics' => bloc['economics']
    }.compact
  end

  def nation_data(nation)
    {
      'tech_level' => { 'code' => nation['highCommonTechLevel'] },
      'low_common_tech_level' => nation['lowCommonTechLevel'],
      'economics' => nation.slice('perCapitaGWP', 'developmentScore').compact.presence
    }.compact
  end

  def generate_name
    return if @language.nil?

    @word_generator ||= WordGenerator.new(language: @language.to_sym)
    @word_generator.generate
  end
end
