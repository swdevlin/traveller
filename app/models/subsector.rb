class Subsector < ApplicationRecord
  include Taggable
  include ClearableParsecs
  include HasReferenceUrl
  include HasWorldStatistics

  normalizes *attribute_names, with: -> { it.presence }

  validates :x, :y, :sector, presence: true
  validates :language, inclusion: { in: -> { WordGenerator.languages.map(&:to_s) }, allow_blank: true }
  belongs_to :sector

  scope :with_build, -> { where.not(build: nil) }
  scope :kept_sector, -> { joins(:sector).where(sectors: { discarded_at: nil }) }

  validates :x, uniqueness: {
    scope: [:y, :sector_id],
    message: 'Subsector already exists'
  }

  def generated?
    generated_at.present?
  end

  def generation_queued?
    JobQueueStatus.pending_subsector_ids.include?(id)
  end

  def effective_language(campaign)
    language.presence || sector.language.presence || campaign.default_language.presence
  end

  def spinward
    return sector.subsectors.find_by(x: x - 1, y: y) if x > 1

    Sector.kept.find_by(x: sector.x - 1, y: sector.y)&.subsectors&.find_by(x: 4, y: y)
  end

  def trailing
    return sector.subsectors.find_by(x: x + 1, y: y) if x < 4

    Sector.kept.find_by(x: sector.x + 1, y: sector.y)&.subsectors&.find_by(x: 1, y: y)
  end

  def coreward
    return sector.subsectors.find_by(x: x, y: y - 1) if y > 1

    Sector.kept.find_by(x: sector.x, y: sector.y + 1)&.subsectors&.find_by(x: x, y: 4)
  end

  def rimward
    return sector.subsectors.find_by(x: x, y: y + 1) if y < 4

    Sector.kept.find_by(x: sector.x, y: sector.y - 1)&.subsectors&.find_by(x: x, y: 1)
  end

  def star_systems_scope
    ul, lr = universal_coordinates
    in_subsector = { x: ul.x..lr.x, y: lr.y..ul.y }

    StarSystem
      .joins(:parsec)
      .where(parsecs: in_subsector)
  end

  def universal_coordinates
    ul,  = sector.universal_coordinates
    ul = ul.dup
    ul.x += (x-1)* 8
    ul.y -= (y-1) * 10
    lr = Coordinate.new(x: ul.x+7, y: ul.y-9)
    return ul, lr
  end

  def parsecs
    ul, lr = universal_coordinates
    Parsec.where(x: ul.x..lr.x, y: lr.y..ul.y)
  end

  def systems_scope
    star_systems_scope
  end

  def worlds_scope
    StellarObject.where(star_system_id: systems_scope.select(:id), type: StellarObject::POPULATED_WORLD_TYPES).populated
  end

  def rogues
    ul, lr = universal_coordinates
    in_subsector = { x: ul.x..lr.x, y: lr.y..ul.y }
    StellarObject
      .joins(:parsec)
      .where(parsecs: in_subsector)
      .where(orbiting_id: nil)
      .order('parsecs.x ASC, parsecs.y DESC')
  end

  def star_systems
    ul, lr = universal_coordinates
    in_subsector = { x: ul.x..lr.x, y: lr.y..ul.y }
    StarSystem
      .joins(:parsec)
      .where(parsecs: in_subsector)
      .order('parsecs.x ASC, parsecs.y DESC')
  end

  def number_of_star_systems
    star_systems.count
  end

  def number_of_rogues
    rogues.count
  end

  def number_of_populated_star_systems
    star_systems
      .where(
        id: StellarObject
          .where("(data -> 'population' ->> 'code')::integer > 0")
          .select(:star_system_id)
      )
      .count
  end

  def number_of_stars
    ul, lr = universal_coordinates
    in_subsector = { x: ul.x..lr.x, y: lr.y..ul.y }

    Star
      .joins(star_system: :parsec)
      .where(parsecs: in_subsector)
      .count
  end

  def allegiances
    ul, lr = universal_coordinates
    in_subsector = { x: ul.x..lr.x, y: lr.y..ul.y }

    Allegiance
      .joins(star_systems: :parsec)
      .where(parsecs: in_subsector.merge(sector_id: sector_id))
      .where.not(allegiances: { id: nil })
      .distinct
  end

  def letter
    (('A'.ord) + (y - 1) * 4 + (x - 1)).chr
  end

  BUILD_SOURCE_LABELS = {
    'traveller_map' => 'TravellerMap',
    'deepnight_books' => 'Deepnight Books',
    'uploaded' => 'Uploaded',
    'homebrew' => 'Homebrew',
    'default' => 'Default'
  }.freeze

  def build_source_label
    return 'Not configured' if build.blank?

    BUILD_SOURCE_LABELS.fetch(build_source, 'Configured')
  end

  def load_deepnight_defaults!
    data = deepnight_sector_data
    return unless data

    apply_deepnight_defaults!(data)
  end

  def apply_deepnight_defaults!(data)
    config = deepnight_config(data)
    return unless config

    self.name = deepnight_entry(data)['name']
    ensure_populated_allegiances(config)
    self.build = YAML.dump(config)
    self.build_source = 'deepnight_books'
  end

  # The build that a sector's source data gives this subsector. Changes nothing, including the data.
  def deepnight_config(data)
    entry = deepnight_entry(data)
    return unless entry

    config = entry.except('name', 'index').deep_dup
    config['unusualChance'] = data['unusualChance'] if !config.key?('unusualChance') && data['unusualChance']
    config['defaultSI']     = data['defaultSI']     if !config.key?('defaultSI') && data['defaultSI']
    config['populated']     = data['populated'].deep_dup if !config.key?('populated') && data['populated'].present?
    normalize_config!(config)
    config
  end

  def load_travellermap_defaults!
    systems = TravellerMap.new.fetch_subsector_systems(sector.x, sector.y, letter)
    return if systems.empty?

    parser = T5TabDelimitedParser.new(systems)
    parser.ensure_allegiances
    parser.ensure_travel_zones
    self.build = parser.build_plan
    self.build_source = 'traveller_map'
  end

  def load_t5_defaults!(text)
    parser = T5TabDelimitedParser.parse(text)
    return if parser.systems.empty?

    plan = parser.build_plans_by_subsector[letter]
    return if plan.nil?

    self.build = plan
    self.build_source = 'uploaded'
  end

  private

  def default_reference_url
    "https://wiki.travellerrpg.com/#{name.tr(' ', '_')}_Subsector"
  end

  def deepnight_entry(data)
    data['subsectors']&.find { |s| s['index'] == letter }
  end

  def deepnight_sector_data
    path = Rails.root.join('db', 'data', 'sector_defaults', "#{sector.x}_#{sector.y}.yaml")
    return nil unless File.exist?(path)

    YAML.safe_load(File.read(path))
  end

  def ensure_populated_allegiances(config)
    pop = config['populated']
    return if pop.nil?

    codes = []
    codes << pop['allegiance']
    %w[before after].each do |region|
      codes << pop.dig(region, 'allegiance')
    end

    Allegiance.ensure_codes(codes)
  end

  def normalize_config!(node)
    case node
    when Hash
      normalize_bodies!(node)
      normalize_bases!(node)
      normalize_star!(node)
      node.each_value { |v| normalize_config!(v) }
    when Array
      node.each { |v| normalize_config!(v) }
    end
  end

  def normalize_bodies!(node)
    return unless node['bodies'].is_a?(Array)

    node['bodies'] = node['bodies'].map do |body|
      if body.is_a?(String)
        { 'uwp' => normalize_uwp_label(body) }
      elsif body.is_a?(Hash) && body['uwp'] && !uwp_code?(body['uwp'])
        body['uwp'] = normalize_uwp_label(body['uwp'])
        body
      else
        body
      end
    end
  end

  def normalize_bases!(node)
    return unless node['bases'].is_a?(String)

    node['bases'] = node['bases'].chars
  end

  def normalize_star!(node)
    return unless node['type'].is_a?(String)
    return unless node['type'].match?(/\A[OBAFGKM]\d\z/)
    return if node.key?('class')

    node['class'] = 'V'
  end

  def uwp_code?(value)
    BuildConfigSchema # Defines UWP_CODE. rubocop:disable Lint/Void
    value.match?(UWP_CODE)
  end

  def normalize_uwp_label(value)
    value.downcase.tr('-', ' ')
  end
end
