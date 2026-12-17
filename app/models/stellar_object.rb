require 'set'

class StellarObject < ApplicationRecord
  include Taggable
  SIZE_CODES = %w[0 S 1 2 3 4 5 6 7 8 9 A B C D E F G H J K L M].freeze
  WORLD_COUNT_TYPES = %w[TerrestrialPlanet PlanetoidBelt GasGiant].freeze
  POPULATED_WORLD_TYPES = %w[TerrestrialPlanet Moon PlanetoidBelt Planetoid].freeze
  EDIT_SECTIONS = %w[general orbital starport physical atmosphere hydrographics population government law_level tech_level].freeze

  STI_TYPES = %w[
    Comet
    GasCloud
    GasGiant
    GravityAnomaly
    InterstellarWreck
    Moon
    PhantomObject
    PlanetoidBelt
    Planetoid
    RadiationCloud
    Relic
    Ring
    SpaceStation
    Star
    TerrestrialPlanet
    UnusualObject
  ].freeze

  include ScrubsMailtoLinks
  include HasOrbit
  include KeepsUneditedPrecision
  include HasReferenceUrl

  attr_accessor :skip_import_callbacks

  normalizes *(attribute_names - %w[data build_log characteristics known]), with: -> { it.presence }
  before_validation { self.data ||= {} }

  before_validation :normalize_size_code

  belongs_to :parsec, optional: true, touch: true
  belongs_to :orbiting, class_name: 'StellarObject', foreign_key: :orbiting_id, optional: true, touch: true
  belongs_to :star_system, optional: true, touch: true

  has_many :stellar_object_trade_codes, dependent: :destroy
  has_many :trade_codes, through: :stellar_object_trade_codes

  before_save :inherit_star_system_from_orbiting, unless: -> { is_a?(Star) }
  before_validation :recalculate_orbit_derived_fields, if: -> { !skip_import_callbacks && orbit_changed? }
  after_save_commit :recalculate_star_system_derived_fields_if_needed, unless: :skip_import_callbacks
  after_destroy_commit :recalculate_star_system_derived_fields_after_destroy

  validates :type, inclusion: { in: STI_TYPES }
  validate :parsec_xor_orbiting_required
  validates :size_code, inclusion: { in: SIZE_CODES }, allow_nil: true

  belongs_to :allegiance, optional: true
  belongs_to :tidal_lock_target, class_name: 'StellarObject', optional: true

  # The generator's tidalLock values. Only 1:1 is a synchronous lock; the others slow the
  # body's rotation under the target's tidal influence without locking it.
  SYNCHRONOUS_TIDAL_LOCK = '1:1'
  TIDAL_EFFECTS = {
    SYNCHRONOUS_TIDAL_LOCK => '1:1 lock',
    '3:2' => '3:2 resonance',
    'prograde' => 'Prograde tidal drag',
    'retrograde' => 'Retrograde tidal drag',
    'day-stretch' => 'Tidal braking'
  }.freeze

  # What kind of tidal effect the tidal_lock_target has on this body. A target chosen by hand
  # carries no generator value, and the edit form only offers it as a lock, so it reads as 1:1.
  def tidal_effect
    return unless tidal_lock_target_id

    TIDAL_EFFECTS.fetch(tidal_effect_value) { tidal_effect_value.to_s.humanize }
  end

  def synchronous_tidal_lock?
    tidal_lock_target_id.present? && tidal_effect_value == SYNCHRONOUS_TIDAL_LOCK
  end

  def tidal_effect_description
    return unless tidal_lock_target

    "#{tidal_effect} with #{tidal_lock_target.display_name}"
  end

  has_many :moons, class_name: 'Moon', foreign_key: :orbiting_id
  has_many :rings, class_name: 'Ring', foreign_key: :orbiting_id

  # True when the generator flagged the body as ringed or it has Ring records
  def ringed?
    data.present? && data.values_at('hasRing', 'has_ring').include?(true) || rings.exists?
  end

  # Named for the planet, else its position in its system.
  def moon_orbit_map_download_filename(extension = 'webp')
    base = [name, [star_system&.name, orbit_sequence].compact_blank.join(' ')].find(&:present?)&.parameterize
    "#{base.presence || 'planet'}-moons.#{extension}"
  end

  # Moons large enough to be worth showing on the subway map
  def significant_moons
    moons.where.not(size_code: %w[0 S]).order(:orbit, :id)
  end

  # Moons and rings both orbit the planet, so they are listed together in orbit order. Rings are always
  # significant: the size filter only applies to moons.
  def moons_and_rings(significant_only: false)
    scope = StellarObject.where(orbiting_id: id, type: %w[Moon Ring]).order(:orbit, :id)
    scope = scope.where(type: 'Ring').or(scope.where.not(size_code: %w[0 S])) if significant_only
    scope
  end


  BY_SIZE_SQL = Arel.sql("array_position(ARRAY['0','S','1','2','3','4','5','6','7','8','9','A','B','C','D','E','F','G','H','J','K','L','M']::text[], size_code)")

  scope :by_size, -> { order(BY_SIZE_SQL) }
  scope :populated, -> { where("(data -> 'population' ->> 'code')::integer > 0") }

  def edit_sections
    EDIT_SECTIONS
  end

  # Bodies this object can be tidally locked to: the body it orbits and, for a moon, that body's star.
  def tidal_lock_target_candidates
    [orbiting, orbiting&.orbiting].select { |body| body.is_a?(Star) || body == orbiting }.compact.uniq
  end

  def orbit_siblings
    orbiting.is_a?(Star) ? orbiting.orbiting_bodies : []
  end

  def size_description
    StellarObjectsHelper::SIZE_DESCRIPTIONS[size_code]
  end

  def size_int
    return nil if size_code == 'S'
    size_code.to_i(16)
  end

  def size_numeric
    return BigDecimal('0.5') if size_code == 'S'
    BigDecimal(size_int)
  end

  def trade_codes_string
    trade_codes.order(:code).pluck(:code).join(' ')
  end

  def self.allowed_data_keys
    []
  end

  def self.sti_class_for(type)
    return unless STI_TYPES.include?(type.to_s)

    type.to_s.safe_constantize
  end

  def self.permitted_params
    [:name, :player_notes, :referee_notes, :tag_list, :language, :known, :reference_url]
  end

  def self.wiki_world_url(name)
    return nil if name.blank?

    "https://wiki.travellerrpg.com/#{ERB::Util.url_encode(name.tr(' ', '_'))}_(world)"
  end

  validates :language, inclusion: { in: -> { WordGenerator.languages.map(&:to_s) }, allow_blank: true }

  def effective_language(campaign)
    language.presence || star_system&.effective_language(campaign) || campaign.default_language.presence
  end

  def jump_shadow
    (diameter || 0) * 100
  end

  def safe_jump_time
    return '0d 0w' if diameter.nil? || diameter <= 0
    kms     = 100.0 * diameter
    seconds = 2.0 * Math.sqrt(kms * 1000.0 / (4 * 9.8))
    watches = (seconds / (60.0 * 60 * 8)).ceil
    days    = watches / 3
    watches -= days * 3
    "#{days}d #{watches}w"
  end

  def effective_jump_shadow_km
    compute_effective_jump_shadow[:km]
  end

  def effective_jump_shadow_source
    compute_effective_jump_shadow[:source]
  end

  def display_name
    return name if name.present?

    "Unnamed #{type_title}"
  end

  # Short label for compact displays: the name if there is one, otherwise the orbit sequence identifier.
  def short_label
    name.presence || orbit_sequence.presence || type_title
  end

  def type_title
    self.class.model_name.human
  end

  def orbiting_star_system
    orbiting&.star_system
  end

  def location_parsec
    parsec || orbiting_star_system&.parsec
  end

  def map_download_filename(extension = 'webp')
    parsec = location_parsec
    base = name.presence&.parameterize
    base ||= "#{parsec.sector.name.parameterize}_#{parsec.hex_code}" if parsec
    "#{base.presence || 'map'}.#{extension}"
  end

  def location_subsector
    location_parsec&.subsector
  end

  def location_sector
    location_parsec&.sector
  end

  # Safe defaults for STI subtypes that don't map these fields in their own
  # generator_data_map, so generic "main world" code paths can call them on
  # any StellarObject without a respond_to? guard. Subtypes that do map the
  # field get a store_accessor method that overrides this default.
  def native_sophont
    false
  end

  def extinct_sophont
    false
  end

  def sophont
    nil
  end

  def extinct_sophont_record
    nil
  end

  def gravity
    nil
  end

  # Days the system this object belongs to has had its orbits advanced (see OrbitAdvancer). Orbit maps include it
  # in their cache keys, because advancing moves bodies without touching them.
  def system_elapsed_days
    orbit_star_system&.elapsed_days.to_i
  end

  private

  def tidal_effect_value
    data&.dig('tidal_lock').presence || SYNCHRONOUS_TIDAL_LOCK
  end

  def compute_effective_jump_shadow
    @compute_effective_jump_shadow ||= begin
      return { km: jump_shadow, source: nil } if orbiting.nil?

      best = { km: jump_shadow, source: nil }

      object_distance_km = orbit_distance_from_parent_km
      star = orbiting
      cumulative_distance_km = object_distance_km

      star_remaining = (star.jump_shadow || 0) - object_distance_km
      best = { km: star_remaining, source: star } if star_remaining > best[:km]

      while star.orbiting.present?
        cumulative_distance_km += star.orbit_distance_from_parent_km
        star = star.orbiting
        ancestor_remaining = (star.jump_shadow || 0) - cumulative_distance_km
        best = { km: ancestor_remaining, source: star } if ancestor_remaining > best[:km]
      end

      best
    end
  end

  def orbit_star_system
    StarSystem.find_by(id: orbiting&.star_system_id)
  end

  def orbit_star_system_for_destroy
    return nil if orbiting.nil?
    return nil if orbiting.destroyed?
    return nil if orbiting.marked_for_destruction?
    StarSystem.find_by(id: orbiting.star_system_id)
  end

  def recalculate_orbit_derived_fields
    self.au = OrbitToAu.convert(orbit)
    hzco_source = orbiting.is_a?(Star) ? orbiting : orbiting&.orbiting
    if hzco_source&.hzco.present?
      reference_orbit = orbiting.is_a?(Star) ? orbit : orbiting.orbit
      self.effective_hzco_deviation = reference_orbit - hzco_source.hzco
    end
  end

  def parsec_xor_orbiting_required
    return if is_a?(Star)

    if parsec_id.present? && orbiting_id.present?
      errors.add(:base, 'Cannot have both parsec and orbiting')
    elsif parsec_id.blank? && orbiting_id.blank?
      errors.add(:base, 'Must have either parsec or orbiting')
    end
  end

  def recalculate_star_system_derived_fields_if_needed
    world_counts = type.in?(WORLD_COUNT_TYPES) && (saved_change_to_orbiting_id? || saved_change_to_type?)
    sophont_flags = respond_to?(:data) && saved_change_to_data? &&
                    data_before_last_save&.slice('native_sophont', 'extinct_sophont') != data&.slice('native_sophont', 'extinct_sophont')

    if world_counts || sophont_flags
      StarSystem.find_by(id: star_system_id)&.recalculate_derived_fields!(world_counts:, sophont_flags:)
    end

    return unless world_counts && saved_change_to_orbiting_id?

    old_star_id = saved_change_to_orbiting_id.first
    StarSystem.find_by(id: Star.where(id: old_star_id).pick(:star_system_id))&.recalculate_derived_fields!(world_counts: true)
  end

  def recalculate_star_system_derived_fields_after_destroy
    world_counts = type.in?(WORLD_COUNT_TYPES)
    sophont_flags = respond_to?(:data) && data&.slice('native_sophont', 'extinct_sophont')&.any? { |_, v| v }

    return if orbiting.nil? || orbiting.destroyed? || orbiting.marked_for_destruction?

    StarSystem.find_by(id: star_system_id)&.recalculate_derived_fields!(world_counts:, sophont_flags:)
  end

  def inherit_star_system_from_orbiting
    self.star_system_id = orbiting&.star_system_id
  end

  def normalize_size_code
    return if size_code.blank?
    self.size_code = size_code.strip.upcase
  end
end
