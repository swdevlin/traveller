class StarSystem < ApplicationRecord
  include Taggable
  include HasReferenceUrl

  # The columns shown on `star_systems/_table`. Order here drives render order in the table.
  TABLE_COLUMNS = %w[location name bases locked uwp trade_codes stars allegiance zone survey_index tags].freeze

  # Include tags from stars, planets, moons, rings, and other system bodies.
  def contained_tags
    (tag_names + Tag.names_for('StellarObject', StellarObject.where(star_system_id: id).select(:id))).uniq.sort_by { [it.downcase, it] }
  end

  # The system's own and contained tags, then those of its subsector, sector and regions (one query for all three).
  def filter_tags
    (contained_tags + surrounding_tag_names).uniq
  end

  attr_accessor :build

  normalizes *(attribute_names - %w[native_sophont extinct_sophont known]), with: -> { it.presence }

  belongs_to :parsec, touch: true
  belongs_to :main_world, class_name: 'StellarObject', optional: true
  belongs_to :allegiance, optional: true
  belongs_to :travel_zone, optional: true

  validates :parsec_id, presence: { message: 'You must select a hex' }
  validates :language, inclusion: { in: -> { WordGenerator.languages.map(&:to_s) }, allow_blank: true }
  validates :survey_index, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 12 }, allow_nil: true

  has_many :stars, class_name: 'Star', foreign_key: :star_system_id, dependent: :destroy
  has_many :jump_route_links_as_from, class_name: 'JumpRouteLink', foreign_key: :from_star_system_id, dependent: :destroy
  has_many :jump_route_links_as_to, class_name: 'JumpRouteLink', foreign_key: :to_star_system_id, dependent: :destroy
  has_many :star_system_facilities, dependent: :destroy
  has_many :facilities, through: :star_system_facilities

  has_many :stellar_objects, through: :stars

  has_many :gas_giants, through: :stars, source: :stellar_objects, class_name: 'GasGiant'
  has_many :planetoid_belts, through: :stars, source: :stellar_objects, class_name: 'PlanetoidBelt'

  validate :main_world_must_be_in_system
  validate :main_world_cannot_be_ring

  # Planets, planetoids and moons that can have a map but don't have one yet. Existing maps
  # (generated or uploaded) are never included, so they are never replaced.
  def mappable_bodies_without_map
    StellarObject.where(star_system_id: id, type: %w[TerrestrialPlanet Planetoid Moon])
                 .where.not(size_code: HasPlanetMap::UNMAPPABLE_SIZE_CODES)
                 .where.not(id: PlanetMap.select(:stellar_object_id))
  end

  def effective_language(campaign)
    language.presence ||
      allegiance&.language.presence ||
      parsec&.subsector&.language.presence ||
      parsec&.sector&.language.presence ||
      campaign.default_language.presence
  end

  def ordered_stars
    stars.order(:orbit_sequence)
  end

  def table_description
    stars.map(&:spectral_classification).join(', ')
  end

  def age
    primary_star.age || ''
  end

  def trade_codes
    main_world&.trade_codes || TradeCode.none
  end

  # Keys into TradeGoodsTable's DM hashes: the main world's trade codes, plus 'ZA'/'ZR' for an
  # Amber or Red travel zone.
  def trade_dm_codes
    zone_codes = case travel_zone&.code
    when 'A' then ['ZA']
    when 'R' then ['ZR']
    else []
    end
    trade_codes.pluck(:code) + zone_codes
  end

  def sector_capital?
    trade_codes.any? { |tc| tc.code == 'Cs' }
  end

  def subsector_capital?
    trade_codes.any? { |tc| tc.code == 'Cp' }
  end

  # Use the preloaded codes when the loaders have them (StarSystemDetailLoader, StarmapSystemLoader).
  def trade_codes_string
    codes = trade_codes.loaded? ? trade_codes.map(&:code).sort : trade_codes.order(:code).pluck(:code)
    codes.join(' ')
  end

  def facilities_string
    codes = facilities.loaded? ? facilities.map(&:code).sort : facilities.order(:code).pluck(:code)
    codes.join(' ')
  end

  # What the generator's /uwp endpoint needs to know about the rest of the system.
  def generator_summary
    { gasGiants: gas_giants.count, planetoidBelts: planetoid_belts.count, bases: facilities.order(:code).pluck(:code) }
  end

  # Days the system's orbits have been advanced since it was generated (see OrbitAdvancer).
  def elapsed_days
    meta&.dig('elapsed_days').to_i
  end

  # Deliberately leaves `updated_at` alone: the sector and subsector maps key on it and show no orbits. The orbit
  # maps key on `elapsed_days` instead (see SubwayMapRendering#map_cache_variant).
  def add_elapsed_days!(days)
    update_columns(meta: (meta || {}).merge('elapsed_days' => elapsed_days + days))
  end

  def primary_star
    @primary_star ||= stars.loaded? ? stars.find { |s| s.orbiting_id.nil? } : stars.find_by(orbiting_id: nil)
  end

  def orbiting_bodies
    bodies = primary_star.stellar_objects.to_a + primary_star.stars.to_a
    bodies.sort_by { |b| b.orbit.to_f }
  end

  def jump_route_links
    JumpRouteLink
      .where('from_star_system_id = ? OR to_star_system_id = ?', id, id)
      .includes(:jump_route, :from_star_system, :to_star_system)
  end

  scope :locked, -> { where(locked: true) }
  scope :unlocked, -> { where(locked: [false, nil]) }

  scope :with_native_sophont, -> {
    where(id: StellarObject.where("stellar_objects.data @> '{\"native_sophont\": true}'").select(:star_system_id))
  }

  def has_gas_giant?
    gas_giant_count.to_i > 0
  end

  def has_populated_world?
    stellar_objects
      .where(type: %w[TerrestrialPlanet Moon PlanetoidBelt Planetoid])
      .where("(stellar_objects.data -> 'population' ->> 'code')::int > 0")
      .exists?
  end

  # Ids (as strings) of the sophonts native to worlds in this system.
  def sophont_ids
    @sophont_ids ||= stellar_objects
                     .where("stellar_objects.data @> '{\"native_sophont\": true}'")
                     .where("stellar_objects.data ->> 'sophont_id' IS NOT NULL")
                     .pluck(Arel.sql("stellar_objects.data ->> 'sophont_id'")).uniq
  end

  # Ids (as strings) of the sophonts extinct on worlds in this system.
  def extinct_sophont_ids
    @extinct_sophont_ids ||= stellar_objects
                             .where("stellar_objects.data @> '{\"extinct_sophont\": true}'")
                             .where("stellar_objects.data ->> 'extinct_sophont_id' IS NOT NULL")
                             .pluck(Arel.sql("stellar_objects.data ->> 'extinct_sophont_id'")).uniq
  end

  def recalculate_sophont_flags!
    recalculate_derived_fields!(sophont_flags: true)
  end

  def recalculate_world_counts!
    recalculate_derived_fields!(world_counts: true)
  end

  def recalculate_derived_fields!(world_counts: false, sophont_flags: false)
    attrs = {}

    if world_counts
      counts = stellar_objects.where(type: StellarObject::WORLD_COUNT_TYPES).group(:type).count
      attrs[:terrestrial_count] = counts.fetch('TerrestrialPlanet', 0)
      attrs[:belt_count]        = counts.fetch('PlanetoidBelt', 0)
      attrs[:gas_giant_count]   = counts.fetch('GasGiant', 0)
    end

    if sophont_flags
      attrs[:native_sophont]  = stellar_objects.where("stellar_objects.data @> '{\"native_sophont\": true}'").exists?
      attrs[:extinct_sophont] = stellar_objects.where("stellar_objects.data @> '{\"extinct_sophont\": true}'").exists?
    end

    update!(attrs) if attrs.any?
  end

  def main_world_uwp
    return nil if main_world_id.nil?

    @main_world_uwp ||= main_world&.uwp
  end

  # A ring has no UWP, so it can never be the main world; callers rendering main world detail use this.
  def main_world_with_uwp?
    main_world.present? && !main_world.is_a?(Ring)
  end

  def main_world_importance
    main_world.respond_to?(:importance) ? main_world.importance : nil
  end

  def main_world_wtn
    main_world.respond_to?(:world_trade_number) ? main_world.world_trade_number : nil
  end

  def main_world_habitability_rating
    main_world.respond_to?(:habitability_rating) ? main_world.habitability_rating : nil
  end

  def main_world_government_code
    main_world.respond_to?(:government_code) ? main_world.government_code : nil
  end

  def main_world_starport_code
    main_world.respond_to?(:starport_code) ? main_world.starport_code : nil
  end

  def main_world_population_code
    main_world.respond_to?(:population_code) ? main_world.population_code : nil
  end

  def pbg
    "#{HexDigit.hex_digit(terrestrial_count)}#{HexDigit.hex_digit(belt_count)}#{HexDigit.hex_digit(gas_giant_count)}"
  end

  def display_name
    return name if name.present?

    "#{parsec.sector.name} #{parsec.hex_code}"
  end

  # e.g. "Regina (Spinward Marches 1910)" — the name, with the sector and hex address.
  def located_name
    location = "#{parsec.sector.name} #{parsec.hex_code}"
    name.present? ? "#{name} (#{location})" : location
  end

  def city_counts_by_stellar_object_id
    City.joins(:stellar_object).where(stellar_objects: { star_system_id: id }).group(:stellar_object_id).count
  end

  # Those of every world in the system, and the nations in them.
  def factions = Faction.joins(:stellar_object).where(stellar_objects: { star_system_id: id })

  def factions? = factions.exists?

  def planetoid_counts_by_belt_id
    Planetoid.where(star_system_id: id).group("(data ->> 'planetoid_belt_id')::int").count
  end

  def effective_reference_url(campaign)
    reference_url.presence || main_world&.effective_reference_url(campaign) || super
  end

  private

  def default_reference_url
    return nil if name.blank?

    sector = parsec&.sector
    return nil unless sector

    "https://wiki.travellerrpg.com/#{name.tr(' ', '_')}_(world)?sector=#{ERB::Util.url_encode(sector.name)}&hex=#{parsec.hex_code}"
  end

  SURROUNDING_TAG_ORDER = %w[Subsector Sector Region].freeze

  # Tags on the subsector, then the sector, then the regions around the system, each group sorted.
  def surrounding_tag_names
    return [] unless parsec

    region_ids = Region.joins(:region_parsecs).where(region_parsecs: { parsec_id: parsec_id }).select(:id)
    taggings = Tagging.where(taggable_type: 'Sector', taggable_id: parsec.sector_id)
                      .or(Tagging.where(taggable_type: 'Region', taggable_id: region_ids))
    taggings = taggings.or(Tagging.where(taggable_type: 'Subsector', taggable_id: parsec.subsector.id)) if parsec.subsector
    Tag.joins(:taggings).merge(taggings).distinct.pluck('taggings.taggable_type', :name)
       .sort_by { |type, name| [SURROUNDING_TAG_ORDER.index(type), name.downcase, name] }
       .map(&:last)
  end

  def main_world_cannot_be_ring
    errors.add(:main_world, 'cannot be a ring') if main_world.is_a?(Ring)
  end

  def main_world_must_be_in_system
    return unless main_world
    return if stellar_objects.exists?(id: main_world_id)
    return if Moon.exists?(star_system_id: id, id: main_world_id)

    errors.add(:main_world, 'must be in system')
  end
end
