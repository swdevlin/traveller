class Sector < ApplicationRecord
  include Taggable
  include Discard::Model
  include ClearableParsecs
  include HasReferenceUrl
  include HasWorldStatistics
  validates :x, :y, presence: true
  validates :language, inclusion: { in: -> { WordGenerator.languages.map(&:to_s) }, allow_blank: true }
  validates :stellar_tidal_locking, inclusion: { in: StellarTidalLocking::VALUES }, allow_nil: true
  normalizes :stellar_tidal_locking, with: -> { it.presence }
  has_many :subsectors, dependent: :destroy
  has_many :parsecs, dependent: :destroy

  include TouchesStarSystems

  # The sector's name is shown with each of its systems. Its parsecs touch it whenever
  # one of them changes, so only a rename counts here.
  def affected_star_systems = StarSystem.where(parsec_id: parsecs.select(:id))

  def touch_star_systems_after_update? = saved_change_to_name?

  attr_accessor :skip_subsector_creation, :default_build_spec, :t5_build_specs, :populate_subsectors,
            :density, :settled, :systems_known, :max_tech_level, :creation_mode, :subsector_settings, :campaign_slug
  after_create_commit :create_subsectors_and_parsecs, unless: :skip_subsector_creation
  after_create_commit :broadcast_created
  after_update_commit :shift_parsec_coordinates, if: -> { saved_change_to_x? || saved_change_to_y? }

  validate :coordinates_unique_with_link
  validate :traveller_map_accessible, if: -> { source == 'traveller_map' && new_record? && x.present? && y.present? }

  def ungenerated_subsectors
    subsectors.reject { |subsector| subsector.generated? }
  end

  # Ungenerated subsectors with no generation job queued or running; these are
  # the ones the user still needs to be prompted to generate.
  def incomplete_subsectors
    queued = queued_subsector_ids
    ungenerated_subsectors.reject { |subsector| queued.include?(subsector.id) }
  end

  # Ungenerated subsectors whose generation is queued or running.
  def generating_subsectors
    queued = queued_subsector_ids
    ungenerated_subsectors.select { |subsector| queued.include?(subsector.id) }
  end

  def queued_subsector_ids
    @queued_subsector_ids ||= JobQueueStatus.pending_subsector_ids
  end

  def effective_language(campaign)
    language.presence || campaign.default_language.presence
  end

  # The stellarTidalLocking directive this sector's source implies when the referee has not chosen one.
  def default_stellar_tidal_locking
    StellarTidalLocking.default_for_source(source)
  end

  def effective_stellar_tidal_locking
    stellar_tidal_locking || default_stellar_tidal_locking
  end

  def traveller_map_url
    "https://travellermap.com/go/#{name.tr(' ', '+')}"
  end

  def default_build_source
    return 'traveller_map' if source == 'traveller_map'
    return 'deepnight' if DeepnightDefaults.available?(self)

    nil
  end

  def universal_coordinates
    ul = Coordinate.new(x*32, y*40)
    lr = ul.clone
    lr.x += 31
    lr.y -= 39

    [ul, lr]
  end

  def upper_left
    Coordinate.new(x*32, y*40)
  end

  def hexes
    ul, lr = universal_coordinates
    Parsec.where(x: ul.x..lr.x, y: lr.y..ul.y)
  end

  def neighbours
    Sector.kept
        .where(x: (x-1..x+1), y: (y-1..y+1))
        .index_by { |s| [s.x, s.y] }
  end

  def centre_coordinate
    ul, lr = universal_coordinates
    Coordinate.new((ul.x + lr.x) / 2, (ul.y + lr.y) / 2)
  end

  def self.nearest_to_origin
    kept.order(Arel.sql('(x * x) + (y * y)')).first
  end

  def get_allegiances
    Allegiance
      .joins(star_systems: :parsec)
      .where(parsecs: { sector_id: id })
      .where.not(allegiances: { id: nil })
      .distinct
  end

  def systems_scope
    StarSystem.where(parsec_id: parsecs.select(:id))
  end

  # Links of network jump routes with either end in this sector, leaving out any that lead to a deleted sector.
  def network_links
    system_ids = systems_scope.select(:id)
    kept_system_ids = StarSystem.joins(parsec: :sector).merge(Sector.kept).select(:id)

    JumpRouteLink.joins(:jump_route).merge(JumpRoute.network)
                 .and(JumpRouteLink.where(from_star_system_id: system_ids).or(JumpRouteLink.where(to_star_system_id: system_ids)))
                 .where(from_star_system_id: kept_system_ids, to_star_system_id: kept_system_ids)
  end

  def worlds_scope
    StellarObject.where(star_system_id: systems_scope.select(:id), type: StellarObject::POPULATED_WORLD_TYPES).populated
  end

  private

  def broadcast_created
    ActionCable.server.broadcast('ui_updates', { event: 'sector_created', sector_id: id })
  end

  def default_reference_url
    "https://wiki.travellerrpg.com/#{name.tr(' ', '_')}_Sector"
  end

  def coordinates_unique_with_link
    return if x.blank? || y.blank?

    existing = Sector.kept.where(x: x, y: y).where.not(id: id).first
    if existing
      safe_name = ERB::Util.h(existing.name)
      slug = campaign_slug || Campaign.find_by(schema_name: Apartment::Tenant.current)&.slug
      path = Rails.application.routes.url_helpers.sector_path(existing, campaign_slug: slug)
      errors.add(:base, %(<a href="#{path}">#{safe_name}</a> already exists at #{x}/#{y}.))
      return
    end

    if Sector.discarded.where(x: x, y: y).where.not(id: id).exists?
      errors.add(:base, "A sector at #{x}/#{y} is still being deleted. Please wait a moment and try again.")
    end
  end

  def shift_parsec_coordinates
    x_old, x_new = saved_changes['x'] || [x, x]
    y_old, y_new = saved_changes['y'] || [y, y]
    # A touch in the same transaction that created the sector leaves the create's changes (nil -> value) behind.
    return if x_old.nil? || y_old.nil?

    x_delta = (x_new - x_old) * 32
    y_delta = (y_new - y_old) * 40
    return if x_delta.zero? && y_delta.zero?

    parsecs.update_all(['x = x + ?, y = y + ?', x_delta, y_delta])
  end

  def traveller_map_accessible
    @traveller_map_subsectors = fetch_subsector_names_from_traveller_map
  rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, JSON::ParserError => e
    Rails.logger.warn "TravellerMap unreachable for #{x}/#{y}: #{e.message}"
    errors.add(:base, 'Traveller Map is currently unreachable. Please try again later.')
  end

  def create_subsectors_and_parsecs
    if source == 'traveller_map' && @traveller_map_sector_metadata.present?
      SectorRouteImporter.new(self, @traveller_map_sector_metadata).call
    end

    return if Rails.env.test?

    subsector_names = instance_variable_defined?(:@traveller_map_subsectors) ? @traveller_map_subsectors : fetch_subsector_names_from_traveller_map if source == 'traveller_map'

    ('A'..'P').each_with_index do |letter, index|
      sx = (index % 4) + 1
      sy = (index / 4) + 1
      custom = subsector_settings&.dig(letter)
      subsector_name = custom&.dig(:name).presence || subsector_names&.dig(letter, 'Name')
      letter_spec = t5_build_specs&.dig(letter) || custom_build_spec(custom)
      CreateSubsectorJob.perform_later(id, letter, sx, sy, subsector_name, letter_spec || default_build_spec, t5_build_specs&.dig(letter) ? 'uploaded' : 'default', populate_subsectors)
    end
  end

  def custom_build_spec(custom)
    return unless custom

    SectorBuildSpec.to_yaml(
      density: custom[:density], known: custom[:known], settled: custom[:settled], max_tech_level: custom[:max_tech_level]
    )
  end

  def fetch_subsector_names_from_traveller_map
    traveller_map = TravellerMap.new
    @traveller_map_sector_metadata = traveller_map.fetch_sector_metadata(x, y)

    if @traveller_map_sector_metadata.blank?
      errors.add(:base, 'Traveller Map is currently unreachable. Please try again later.')
      return nil
    end

    (@traveller_map_sector_metadata['Subsectors'] || []).index_by { |s| s['Index'] }
  end
end
