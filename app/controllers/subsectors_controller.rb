class SubsectorsController < ApplicationController
  include UrlTokenVerification
  include HexMapBases
  include HexMapRogueObjects
  include HexMapOverlays
  include HexMapParsecLabels
  include StrategicMapData
  optional_authentication only: %i[map strategic_map resource_map heat_map tech_level_map habitability_map government_map]
  before_action :set_subsector, except: :index
  before_action :set_counts, only: %i[show populate]
  # GET /subsectors or /subsectors.json
  def index
    @subsectors = Subsector.all
  end

  # GET /subsectors/1 or /subsectors/1.json
  def show
    ul, = @subsector.universal_coordinates
    @starmap_center = [ul.x + 4, ul.y - 5]
    @star_systems = @subsector.star_systems.includes(:parsec, :allegiance, :travel_zone, :main_world, stars: [])

    @allegiance_count = @subsector.allegiances.count
    @subsector_total_population = @subsector.total_population
    @subsector_highest_tech_level_code = @subsector.highest_tech_level_world&.tech_level_code
    @subsector_highest_population_world = @subsector.highest_population_world
  end

  def statistics
    @governments_by_code  = Government.all.index_by(&:code)
    @law_levels_by_code   = LawLevel.all.index_by(&:code)
    @tech_levels_by_code  = TechLevel.all.index_by(&:code)
    @allegiances_by_id    = Allegiance.all.index_by(&:id)
    @travel_zones_by_id   = TravelZone.all.index_by(&:id)
    @facilities_by_id     = Facility.all.index_by(&:id)
    @trade_codes_by_id    = TradeCode.all.index_by(&:id)

    render layout: false
  end

  # GET /subsectors/1/edit
  def edit
  end

  def populate
    unless @subsector.build.present?
      populate_build_from_template!
    end
  end

  def generate
    build_yaml = params.dig(:subsector, :build).presence || @subsector.build.presence
    unless build_yaml
      return redirect_to populate_subsector_path(@subsector),
                         notice: 'This subsector has no build configuration yet. Review the starting template below, then generate.'
    end

    validator = BuildConfigValidator.new(build_yaml)

    unless validator.valid?
      @build_yaml = build_yaml
      @build_errors = validator.errors

      flash.now[:alert] = "Invalid build configuration (#{@build_errors.size} issues)."
      render :populate, status: :unprocessable_entity and return
    end

    normalized_yaml = normalize_build_yaml(build_yaml)
    @subsector.build = normalized_yaml
    @subsector.build_source ||= 'default'
    @subsector.save!
    GenerateSubsectorJob.perform_later(@subsector.id, normalized_yaml)
    track_regeneration FeatureUsage::RegenerationMetric::SUBSECTOR, @subsector if @subsector.generated?
    redirect_to subsector_path(@subsector), notice: 'Subsector generation task created.'
  end

  def load_defaults
    source = @subsector.sector.default_build_source

    unless source
      return redirect_to edit_subsector_path(@subsector), alert: 'No default build source is configured for this sector.'
    end

    if source == 'deepnight'
      @subsector.load_deepnight_defaults!
    else
      @subsector.load_travellermap_defaults!
    end

    if @subsector.build.present? && @subsector.save
      redirect_to edit_subsector_path(@subsector), notice: 'Defaults loaded.'
    else
      redirect_to edit_subsector_path(@subsector), alert: 'No defaults found for this sector.'
    end
  end

  def defaults_source
    @default_build_source = @subsector.sector.default_build_source
  end

  def upload_t5
    file = params[:t5_file]
    unless file.present?
      return redirect_to edit_subsector_path(@subsector), alert: 'Please choose a T5 Tab Delimited file.'
    end

    begin
      @subsector.load_t5_defaults!(file.read)
    rescue T5TabDelimitedParser::InvalidFile => e
      return redirect_to edit_subsector_path(@subsector), alert: e.message
    end
    if @subsector.build.present? && @subsector.save
      redirect_to edit_subsector_path(@subsector), notice: 'T5 file loaded.'
    else
      redirect_to edit_subsector_path(@subsector), alert: 'No systems found in the uploaded file.'
    end
  end

  def derive_build
    @derived_yaml = SubsectorBuildConfigExporter.new(@subsector).to_yaml
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to populate_subsector_path(@subsector) }
    end
  end

  def star_systems_table
    @star_systems = @subsector.star_systems.includes(:parsec, :allegiance, :travel_zone, :main_world, stars: [])
    render layout: false
  end

  def map
    @show_map_links = owns_campaign?
    @star_systems = @subsector.star_systems.includes({ parsec: { sector: :subsectors } }, :allegiance, :travel_zone, stars: [], main_world: :trade_codes)

    @cols = 8
    @rows = 10

    sector_ul = @subsector.sector.upper_left
    sub_ul, _sub_lr = sector_ul.subsector_corners(@subsector)
    @ul = sub_ul

    if params[:highlight].present?
      highlighted_parsec = Parsec.find_by(id: params[:highlight])
      @highlight_hex = highlighted_parsec&.hex_code
      if highlighted_parsec
        hcol = highlighted_parsec.x - sub_ul.x + 1
        hrow = sub_ul.y - highlighted_parsec.y + 1
        @highlight_pos = [hcol, hrow] if (1..8).cover?(hcol) && (1..10).cover?(hrow)
      end
    end

    @compact = params[:compact].present?
    @transparent = params[:transparent].present?

    max_updated = @star_systems.maximum(:updated_at)
    max_parsec_updated = @subsector.parsecs.maximum(:updated_at)
    subsector_parsecs = @subsector.parsecs
    region_parsec_max = RegionParsec.where(parsec_id: subsector_parsecs).maximum(:updated_at)
    region_record_max = Region.joins(:region_parsecs).where(region_parsecs: { parsec_id: subsector_parsecs }).maximum(:updated_at)
    region_max_updated = [region_parsec_max, region_record_max].compact.max
    jump_max_updated = JumpLog.maximum(:updated_at)
    star_system_subquery = @subsector.star_systems_scope.select(:id)
    jump_route_link_max_updated = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .maximum(:updated_at)
    rogue_max_updated = StellarObject
      .where(parsec_id: subsector_parsecs.select(:id), orbiting_id: nil)
      .where(type: %w[GasGiant Comet])
      .maximum(:updated_at)
    rogue_object_max_updated = StellarObject
      .where(parsec_id: subsector_parsecs.select(:id), orbiting_id: nil)
      .where.not(type: %w[GasGiant Comet Star])
      .maximum(:updated_at)
    rogue_count = StellarObject.where(parsec_id: subsector_parsecs.select(:id), orbiting_id: nil).count
    facility_max_updated = StarSystemFacility
      .where(star_system_id: star_system_subquery)
      .maximum(:updated_at)
    auth_variant = owns_campaign? ? 'auth' : 'public'
    version = Digest::SHA256.hexdigest([
      @subsector.updated_at.to_i,
      max_updated.to_i,
      @star_systems.size,
      max_parsec_updated.to_i,
      region_max_updated.to_i,
      jump_max_updated.to_i,
      jump_route_link_max_updated.to_i,
      rogue_max_updated.to_i,
      rogue_object_max_updated.to_i,
      rogue_count,
      facility_max_updated.to_i,
      current_campaign.updated_at.to_i,
      SurveyOverlay.maximum(:updated_at).to_i,
      SurveyOverlay.count,
      MAP_TEMPLATE_VERSION
    ].join('-'))
    cache_key = "subsector_map/#{current_campaign.id}/#{@subsector.id}/#{@highlight_hex}/#{@compact}/#{@transparent}/#{version}/#{auth_variant}"

    build_survey_overlays_data

    fresh_when etag: cache_key, last_modified: [@subsector.updated_at, max_updated, max_parsec_updated, region_max_updated, jump_max_updated, jump_route_link_max_updated].compact.max
    return if performed?

    @parsecs_by_pos = build_parsecs_by_pos(@subsector.parsecs, sub_ul, sector_ul: sector_ul)
    @map_label_icons = build_parsec_label_icons(@parsecs_by_pos)

    @systems_by_pos = @star_systems.each_with_object({}) do |sys, h|
      col = sys.parsec.x - sub_ul.x + 1
      row = sub_ul.y - sys.parsec.y + 1
      h[[col, row]] = sys
    end
    build_bases_data
    build_rogue_objects_data(subsector_parsecs.select(:id))

    subsector_parsec_ids = @parsecs_by_pos.values.map { |v| v[:id] }
    subsector_parsec_subquery = @subsector.parsecs.select(:id)

    jump_pairs = JumpLog
      .where(from_parsec_id: subsector_parsec_subquery)
      .or(JumpLog.where(to_parsec_id: subsector_parsec_subquery))
      .pluck(:from_parsec_id, :to_parsec_id)
    jump_parsec_ids = jump_pairs.flatten.to_set & subsector_parsec_ids.to_set
    build_jump_log_overlay(jump_pairs, sub_ul)

    parsec_id_to_pos = @parsecs_by_pos.each_with_object({}) { |(pos, data), h| h[data[:id]] = pos }
    @jump_highlight_positions = jump_parsec_ids.filter_map { |pid| parsec_id_to_pos[pid] }.to_set

    @jump_route_links_for_map = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .includes(:jump_route, from_star_system: :parsec, to_star_system: :parsec)

    @region_fills_by_pos, @region_labels, @region_borders = helpers.regions_for_map(
      subsector_parsecs,
      sub_ul,
      visible_col: 1..8,
      visible_row: 1..10,
      authenticated: owns_campaign?
    )

    rogue_data = StellarObject
      .where(parsec_id: subsector_parsecs.select(:id), orbiting_id: nil)
      .where(type: %w[GasGiant Comet])
      .pluck(:parsec_id, :type)
    @rogues_by_pos = rogue_data.each_with_object({}) do |(pid, t), h|
      pos = parsec_id_to_pos[pid]
      next unless pos
      h[pos] ||= Set.new
      h[pos] << t
    end.transform_values do |types|
      ordered = []
      ordered << :gas_giant if types.include?('GasGiant')
      ordered << :comet     if types.include?('Comet')
      ordered
    end

    respond_to do |format|
      format.svg do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
      format.html do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
    end
  end

  STRATEGIC_MAP_TEMPLATE_VERSION  = 24
  RESOURCE_MAP_TEMPLATE_VERSION   = 21
  HEAT_MAP_TEMPLATE_VERSION       = 21
  TECH_LEVEL_MAP_TEMPLATE_VERSION = 5
  HABITABILITY_MAP_TEMPLATE_VERSION = 5
  GOVERNMENT_MAP_TEMPLATE_VERSION = 5

  def strategic_map
    @map_mode          = :strategic
    @show_heat_overlay = params[:heat] == 'true'
    @hex_size          = 50
    @show_map_links    = owns_campaign?
    @star_systems = @subsector.star_systems.includes(
      :parsec, :allegiance, :travel_zone, :facilities, stars: [], main_world: :trade_codes
    )

    @cols = 8
    @rows = 10

    sector_ul = @subsector.sector.upper_left
    sub_ul, _sub_lr = sector_ul.subsector_corners(@subsector)
    @ul = sub_ul

    max_updated            = @star_systems.maximum(:updated_at)
    max_parsec_updated     = @subsector.parsecs.maximum(:updated_at)
    subsector_parsecs      = @subsector.parsecs
    region_parsec_max      = RegionParsec.where(parsec_id: subsector_parsecs).maximum(:updated_at)
    region_record_max      = Region.joins(:region_parsecs).where(region_parsecs: { parsec_id: subsector_parsecs }).maximum(:updated_at)
    region_max_updated     = [region_parsec_max, region_record_max].compact.max
    star_system_subquery   = @subsector.star_systems_scope.select(:id)
    jump_route_link_max    = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .maximum(:updated_at)
    facility_max_updated   = StarSystemFacility.where(star_system_id: star_system_subquery).maximum(:updated_at)
    stellar_object_max     = StellarObject.where(star_system_id: star_system_subquery).maximum(:updated_at)
    auth_variant           = owns_campaign? ? 'auth' : 'public'

    version = Digest::SHA256.hexdigest([
      @subsector.updated_at.to_i,
      max_updated.to_i,
      @star_systems.size,
      max_parsec_updated.to_i,
      region_max_updated.to_i,
      jump_route_link_max.to_i,
      facility_max_updated.to_i,
      stellar_object_max.to_i,
      current_campaign.updated_at.to_i,
      STRATEGIC_MAP_TEMPLATE_VERSION
    ].join('-'))

    heat_variant = @show_heat_overlay ? 'heat' : 'no-heat'
    cache_key = "strategic_map/#{current_campaign.id}/#{@subsector.id}/#{version}/#{auth_variant}/#{heat_variant}"

    fresh_when etag: cache_key,
               last_modified: [@subsector.updated_at, max_updated, max_parsec_updated, region_max_updated, jump_route_link_max].compact.max
    return if performed?

    @parsecs_by_pos = build_parsecs_by_pos(@subsector.parsecs, sub_ul, sector_ul: sector_ul)
    @map_label_icons = build_parsec_label_icons(@parsecs_by_pos)

    @systems_by_pos = @star_systems.each_with_object({}) do |sys, h|
      col = sys.parsec.x - sub_ul.x + 1
      row = sub_ul.y - sys.parsec.y + 1
      h[[col, row]] = sys
    end

    build_bases_data
    build_rogue_objects_data(subsector_parsecs.select(:id))
    build_strategic_data

    parsec_id_to_pos = @parsecs_by_pos.each_with_object({}) { |(pos, data), h| h[data[:id]] = pos }

    @jump_route_links_for_map = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .includes(:jump_route, from_star_system: :parsec, to_star_system: :parsec)

    _, @region_labels, @region_borders = helpers.regions_for_map(
      subsector_parsecs,
      sub_ul,
      visible_col: 1..8,
      visible_row: 1..10,
      authenticated: owns_campaign?
    )
    @region_fills_by_pos = {}

    rogue_data = StellarObject
      .where(parsec_id: subsector_parsecs.select(:id), orbiting_id: nil)
      .where(type: %w[GasGiant Comet])
      .pluck(:parsec_id, :type)
    @rogues_by_pos = rogue_data.each_with_object({}) do |(pid, t), h|
      pos = parsec_id_to_pos[pid]
      next unless pos
      h[pos] ||= Set.new
      h[pos] << t
    end.transform_values do |types|
      ordered = []
      ordered << :gas_giant if types.include?('GasGiant')
      ordered << :comet     if types.include?('Comet')
      ordered
    end

    respond_to do |format|
      format.svg do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
      format.html do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
    end
  end

  def resource_map
    @map_mode          = :resource
    @show_heat_overlay = params[:heat] == 'true'
    @hex_size          = 50
    @show_map_links    = owns_campaign?
    @star_systems = @subsector.star_systems.includes(
      :parsec, :allegiance, :travel_zone, :facilities, stars: [], main_world: :trade_codes
    )

    @cols = 8
    @rows = 10

    sector_ul = @subsector.sector.upper_left
    sub_ul, _sub_lr = sector_ul.subsector_corners(@subsector)
    @ul = sub_ul

    max_updated            = @star_systems.maximum(:updated_at)
    max_parsec_updated     = @subsector.parsecs.maximum(:updated_at)
    subsector_parsecs      = @subsector.parsecs
    region_parsec_max      = RegionParsec.where(parsec_id: subsector_parsecs).maximum(:updated_at)
    region_record_max      = Region.joins(:region_parsecs).where(region_parsecs: { parsec_id: subsector_parsecs }).maximum(:updated_at)
    region_max_updated     = [region_parsec_max, region_record_max].compact.max
    star_system_subquery   = @subsector.star_systems_scope.select(:id)
    jump_route_link_max    = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .maximum(:updated_at)
    facility_max_updated   = StarSystemFacility.where(star_system_id: star_system_subquery).maximum(:updated_at)
    stellar_object_max     = StellarObject.where(star_system_id: star_system_subquery).maximum(:updated_at)
    auth_variant           = owns_campaign? ? 'auth' : 'public'

    version = Digest::SHA256.hexdigest([
      @subsector.updated_at.to_i,
      max_updated.to_i,
      @star_systems.size,
      max_parsec_updated.to_i,
      region_max_updated.to_i,
      jump_route_link_max.to_i,
      facility_max_updated.to_i,
      stellar_object_max.to_i,
      current_campaign.updated_at.to_i,
      RESOURCE_MAP_TEMPLATE_VERSION
    ].join('-'))

    heat_variant = @show_heat_overlay ? 'heat' : 'no-heat'
    cache_key = "resource_map/#{current_campaign.id}/#{@subsector.id}/#{version}/#{auth_variant}/#{heat_variant}"

    fresh_when etag: cache_key,
               last_modified: [@subsector.updated_at, max_updated, max_parsec_updated, region_max_updated, jump_route_link_max].compact.max
    return if performed?

    @parsecs_by_pos = build_parsecs_by_pos(@subsector.parsecs, sub_ul, sector_ul: sector_ul)
    @map_label_icons = build_parsec_label_icons(@parsecs_by_pos)

    @systems_by_pos = @star_systems.each_with_object({}) do |sys, h|
      col = sys.parsec.x - sub_ul.x + 1
      row = sub_ul.y - sys.parsec.y + 1
      h[[col, row]] = sys
    end

    build_bases_data
    build_rogue_objects_data(subsector_parsecs.select(:id))
    build_strategic_data

    parsec_id_to_pos = @parsecs_by_pos.each_with_object({}) { |(pos, data), h| h[data[:id]] = pos }

    @jump_route_links_for_map = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .includes(:jump_route, from_star_system: :parsec, to_star_system: :parsec)

    _, @region_labels, @region_borders = helpers.regions_for_map(
      subsector_parsecs,
      sub_ul,
      visible_col: 1..8,
      visible_row: 1..10,
      authenticated: owns_campaign?
    )
    @region_fills_by_pos = {}

    rogue_data = StellarObject
      .where(parsec_id: subsector_parsecs.select(:id), orbiting_id: nil)
      .where(type: %w[GasGiant Comet])
      .pluck(:parsec_id, :type)
    @rogues_by_pos = rogue_data.each_with_object({}) do |(pid, t), h|
      pos = parsec_id_to_pos[pid]
      next unless pos
      h[pos] ||= Set.new
      h[pos] << t
    end.transform_values do |types|
      ordered = []
      ordered << :gas_giant if types.include?('GasGiant')
      ordered << :comet     if types.include?('Comet')
      ordered
    end

    respond_to do |format|
      format.svg do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
      format.html do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
    end
  end

  def heat_map
    @map_mode  = :heat
    @hex_size  = 50
    @show_map_links = owns_campaign?
    @star_systems = @subsector.star_systems.includes(
      :parsec, :allegiance, :travel_zone, :facilities, stars: [], main_world: :trade_codes
    )

    @cols = 8
    @rows = 10

    sector_ul = @subsector.sector.upper_left
    sub_ul, _sub_lr = sector_ul.subsector_corners(@subsector)
    @ul = sub_ul

    max_updated            = @star_systems.maximum(:updated_at)
    max_parsec_updated     = @subsector.parsecs.maximum(:updated_at)
    subsector_parsecs      = @subsector.parsecs
    region_parsec_max      = RegionParsec.where(parsec_id: subsector_parsecs).maximum(:updated_at)
    region_record_max      = Region.joins(:region_parsecs).where(region_parsecs: { parsec_id: subsector_parsecs }).maximum(:updated_at)
    region_max_updated     = [region_parsec_max, region_record_max].compact.max
    star_system_subquery   = @subsector.star_systems_scope.select(:id)
    jump_route_link_max    = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .maximum(:updated_at)
    facility_max_updated   = StarSystemFacility.where(star_system_id: star_system_subquery).maximum(:updated_at)
    stellar_object_max     = StellarObject.where(star_system_id: star_system_subquery).maximum(:updated_at)
    auth_variant           = owns_campaign? ? 'auth' : 'public'

    version = Digest::SHA256.hexdigest([
      @subsector.updated_at.to_i,
      max_updated.to_i,
      @star_systems.size,
      max_parsec_updated.to_i,
      region_max_updated.to_i,
      jump_route_link_max.to_i,
      facility_max_updated.to_i,
      stellar_object_max.to_i,
      current_campaign.updated_at.to_i,
      HEAT_MAP_TEMPLATE_VERSION
    ].join('-'))

    cache_key = "heat_map/#{current_campaign.id}/#{@subsector.id}/#{version}/#{auth_variant}"

    fresh_when etag: cache_key,
               last_modified: [@subsector.updated_at, max_updated, max_parsec_updated, region_max_updated, jump_route_link_max].compact.max
    return if performed?

    @parsecs_by_pos = build_parsecs_by_pos(@subsector.parsecs, sub_ul, sector_ul: sector_ul)
    @map_label_icons = build_parsec_label_icons(@parsecs_by_pos)

    @systems_by_pos = @star_systems.each_with_object({}) do |sys, h|
      col = sys.parsec.x - sub_ul.x + 1
      row = sub_ul.y - sys.parsec.y + 1
      h[[col, row]] = sys
    end

    build_bases_data
    build_rogue_objects_data(subsector_parsecs.select(:id))
    build_strategic_data

    parsec_id_to_pos = @parsecs_by_pos.each_with_object({}) { |(pos, data), h| h[data[:id]] = pos }

    @jump_route_links_for_map = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .includes(:jump_route, from_star_system: :parsec, to_star_system: :parsec)

    _, @region_labels, @region_borders = helpers.regions_for_map(
      subsector_parsecs,
      sub_ul,
      visible_col: 1..8,
      visible_row: 1..10,
      authenticated: owns_campaign?
    )
    @region_fills_by_pos = {}

    rogue_data = StellarObject
      .where(parsec_id: subsector_parsecs.select(:id), orbiting_id: nil)
      .where(type: %w[GasGiant Comet])
      .pluck(:parsec_id, :type)
    @rogues_by_pos = rogue_data.each_with_object({}) do |(pid, t), h|
      pos = parsec_id_to_pos[pid]
      next unless pos
      h[pos] ||= Set.new
      h[pos] << t
    end.transform_values do |types|
      ordered = []
      ordered << :gas_giant if types.include?('GasGiant')
      ordered << :comet     if types.include?('Comet')
      ordered
    end

    respond_to do |format|
      format.svg do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
      format.html do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
    end
  end

  def tech_level_map
    @map_mode = :tech_level
    @hex_size = 50
    @show_map_links = owns_campaign?
    @star_systems = @subsector.star_systems.includes(
      :parsec, :allegiance, :travel_zone, stars: [], main_world: :trade_codes
    )

    @cols = 8
    @rows = 10

    sector_ul = @subsector.sector.upper_left
    sub_ul, _sub_lr = sector_ul.subsector_corners(@subsector)
    @ul = sub_ul

    max_updated            = @star_systems.maximum(:updated_at)
    max_parsec_updated     = @subsector.parsecs.maximum(:updated_at)
    subsector_parsecs      = @subsector.parsecs
    region_parsec_max      = RegionParsec.where(parsec_id: subsector_parsecs).maximum(:updated_at)
    region_record_max      = Region.joins(:region_parsecs).where(region_parsecs: { parsec_id: subsector_parsecs }).maximum(:updated_at)
    region_max_updated     = [region_parsec_max, region_record_max].compact.max
    star_system_subquery   = @subsector.star_systems_scope.select(:id)
    jump_route_link_max    = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .maximum(:updated_at)
    stellar_object_max     = StellarObject.where(star_system_id: star_system_subquery).maximum(:updated_at)
    auth_variant           = owns_campaign? ? 'auth' : 'public'

    version = Digest::SHA256.hexdigest([
      @subsector.updated_at.to_i,
      max_updated.to_i,
      @star_systems.size,
      max_parsec_updated.to_i,
      region_max_updated.to_i,
      jump_route_link_max.to_i,
      stellar_object_max.to_i,
      current_campaign.updated_at.to_i,
      TECH_LEVEL_MAP_TEMPLATE_VERSION
    ].join('-'))

    cache_key = "tech_level_map/#{current_campaign.id}/#{@subsector.id}/#{version}/#{auth_variant}"

    fresh_when etag: cache_key,
               last_modified: [@subsector.updated_at, max_updated, max_parsec_updated, region_max_updated, jump_route_link_max].compact.max
    return if performed?

    @parsecs_by_pos = build_parsecs_by_pos(@subsector.parsecs, sub_ul, sector_ul: sector_ul)
    @map_label_icons = build_parsec_label_icons(@parsecs_by_pos)

    @systems_by_pos = @star_systems.each_with_object({}) do |sys, h|
      col = sys.parsec.x - sub_ul.x + 1
      row = sub_ul.y - sys.parsec.y + 1
      h[[col, row]] = sys
    end

    build_bases_data
    build_rogue_objects_data(subsector_parsecs.select(:id))

    parsec_id_to_pos = @parsecs_by_pos.each_with_object({}) { |(pos, data), h| h[data[:id]] = pos }

    @jump_route_links_for_map = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .includes(:jump_route, from_star_system: :parsec, to_star_system: :parsec)

    _, @region_labels, @region_borders = helpers.regions_for_map(
      subsector_parsecs,
      sub_ul,
      visible_col: 1..8,
      visible_row: 1..10,
      authenticated: owns_campaign?
    )
    @region_fills_by_pos = {}

    rogue_data = StellarObject
      .where(parsec_id: subsector_parsecs.select(:id), orbiting_id: nil)
      .where(type: %w[GasGiant Comet])
      .pluck(:parsec_id, :type)
    @rogues_by_pos = rogue_data.each_with_object({}) do |(pid, t), h|
      pos = parsec_id_to_pos[pid]
      next unless pos
      h[pos] ||= Set.new
      h[pos] << t
    end.transform_values do |types|
      ordered = []
      ordered << :gas_giant if types.include?('GasGiant')
      ordered << :comet     if types.include?('Comet')
      ordered
    end

    respond_to do |format|
      format.svg do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
      format.html do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
    end
  end

  def habitability_map
    @map_mode = :habitability
    @hex_size = 50
    @show_map_links = owns_campaign?
    @star_systems = @subsector.star_systems.includes(
      :parsec, :allegiance, :travel_zone, stars: [], main_world: :trade_codes
    )

    @cols = 8
    @rows = 10

    sector_ul = @subsector.sector.upper_left
    sub_ul, _sub_lr = sector_ul.subsector_corners(@subsector)
    @ul = sub_ul

    max_updated            = @star_systems.maximum(:updated_at)
    max_parsec_updated     = @subsector.parsecs.maximum(:updated_at)
    subsector_parsecs      = @subsector.parsecs
    region_parsec_max      = RegionParsec.where(parsec_id: subsector_parsecs).maximum(:updated_at)
    region_record_max      = Region.joins(:region_parsecs).where(region_parsecs: { parsec_id: subsector_parsecs }).maximum(:updated_at)
    region_max_updated     = [region_parsec_max, region_record_max].compact.max
    star_system_subquery   = @subsector.star_systems_scope.select(:id)
    jump_route_link_max    = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .maximum(:updated_at)
    stellar_object_max     = StellarObject.where(star_system_id: star_system_subquery).maximum(:updated_at)
    auth_variant           = owns_campaign? ? 'auth' : 'public'
    theme_light            = helpers.current_theme_light?
    theme_variant          = theme_light ? 'light' : 'dark'

    version = Digest::SHA256.hexdigest([
      @subsector.updated_at.to_i,
      max_updated.to_i,
      @star_systems.size,
      max_parsec_updated.to_i,
      region_max_updated.to_i,
      jump_route_link_max.to_i,
      stellar_object_max.to_i,
      current_campaign.updated_at.to_i,
      HABITABILITY_MAP_TEMPLATE_VERSION
    ].join('-'))

    cache_key = "habitability_map/#{current_campaign.id}/#{@subsector.id}/#{version}/#{auth_variant}/#{theme_variant}"

    fresh_when etag: cache_key,
               last_modified: [@subsector.updated_at, max_updated, max_parsec_updated, region_max_updated, jump_route_link_max].compact.max
    return if performed?

    @parsecs_by_pos = build_parsecs_by_pos(@subsector.parsecs, sub_ul, sector_ul: sector_ul)
    @map_label_icons = build_parsec_label_icons(@parsecs_by_pos)

    @systems_by_pos = @star_systems.each_with_object({}) do |sys, h|
      col = sys.parsec.x - sub_ul.x + 1
      row = sub_ul.y - sys.parsec.y + 1
      h[[col, row]] = sys
    end

    build_bases_data
    build_rogue_objects_data(subsector_parsecs.select(:id))

    @habitability_colour_by_pos = @systems_by_pos.each_with_object({}) do |(pos, sys), h|
      colour = StellarObjectsHelper.habitability_colour(sys.main_world_habitability_rating, light: theme_light)
      h[pos] = colour if colour
    end
    @habitability_default_bg = theme_light ? '#ffffff' : '#000000'

    parsec_id_to_pos = @parsecs_by_pos.each_with_object({}) { |(pos, data), h| h[data[:id]] = pos }

    @jump_route_links_for_map = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .includes(:jump_route, from_star_system: :parsec, to_star_system: :parsec)

    _, @region_labels, @region_borders = helpers.regions_for_map(
      subsector_parsecs,
      sub_ul,
      visible_col: 1..8,
      visible_row: 1..10,
      authenticated: owns_campaign?
    )
    @region_fills_by_pos = {}

    rogue_data = StellarObject
      .where(parsec_id: subsector_parsecs.select(:id), orbiting_id: nil)
      .where(type: %w[GasGiant Comet])
      .pluck(:parsec_id, :type)
    @rogues_by_pos = rogue_data.each_with_object({}) do |(pid, t), h|
      pos = parsec_id_to_pos[pid]
      next unless pos
      h[pos] ||= Set.new
      h[pos] << t
    end.transform_values do |types|
      ordered = []
      ordered << :gas_giant if types.include?('GasGiant')
      ordered << :comet     if types.include?('Comet')
      ordered
    end

    respond_to do |format|
      format.svg do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
      format.html do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
    end
  end

  def government_map
    @map_mode = :government
    @hex_size = 50
    @show_map_links = owns_campaign?
    @governments_by_code = Government.all.index_by(&:code)
    @star_systems = @subsector.star_systems.includes(
      :parsec, :allegiance, :travel_zone, stars: [], main_world: :trade_codes
    )

    @cols = 8
    @rows = 10

    sector_ul = @subsector.sector.upper_left
    sub_ul, _sub_lr = sector_ul.subsector_corners(@subsector)
    @ul = sub_ul

    max_updated            = @star_systems.maximum(:updated_at)
    max_parsec_updated     = @subsector.parsecs.maximum(:updated_at)
    subsector_parsecs      = @subsector.parsecs
    region_parsec_max      = RegionParsec.where(parsec_id: subsector_parsecs).maximum(:updated_at)
    region_record_max      = Region.joins(:region_parsecs).where(region_parsecs: { parsec_id: subsector_parsecs }).maximum(:updated_at)
    region_max_updated     = [region_parsec_max, region_record_max].compact.max
    star_system_subquery   = @subsector.star_systems_scope.select(:id)
    jump_route_link_max    = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .maximum(:updated_at)
    stellar_object_max     = StellarObject.where(star_system_id: star_system_subquery).maximum(:updated_at)
    government_max_updated = Government.maximum(:updated_at)
    auth_variant           = owns_campaign? ? 'auth' : 'public'

    version = Digest::SHA256.hexdigest([
      @subsector.updated_at.to_i,
      max_updated.to_i,
      @star_systems.size,
      max_parsec_updated.to_i,
      region_max_updated.to_i,
      jump_route_link_max.to_i,
      stellar_object_max.to_i,
      government_max_updated.to_i,
      current_campaign.updated_at.to_i,
      GOVERNMENT_MAP_TEMPLATE_VERSION
    ].join('-'))

    cache_key = "government_map/#{current_campaign.id}/#{@subsector.id}/#{version}/#{auth_variant}"

    fresh_when etag: cache_key,
               last_modified: [@subsector.updated_at, max_updated, max_parsec_updated, region_max_updated, jump_route_link_max].compact.max
    return if performed?

    @parsecs_by_pos = build_parsecs_by_pos(@subsector.parsecs, sub_ul, sector_ul: sector_ul)
    @map_label_icons = build_parsec_label_icons(@parsecs_by_pos)

    @systems_by_pos = @star_systems.each_with_object({}) do |sys, h|
      col = sys.parsec.x - sub_ul.x + 1
      row = sub_ul.y - sys.parsec.y + 1
      h[[col, row]] = sys
    end

    build_bases_data
    build_rogue_objects_data(subsector_parsecs.select(:id))

    parsec_id_to_pos = @parsecs_by_pos.each_with_object({}) { |(pos, data), h| h[data[:id]] = pos }

    @jump_route_links_for_map = JumpRouteLink
      .where(from_star_system_id: star_system_subquery)
      .or(JumpRouteLink.where(to_star_system_id: star_system_subquery))
      .includes(:jump_route, from_star_system: :parsec, to_star_system: :parsec)

    _, @region_labels, @region_borders = helpers.regions_for_map(
      subsector_parsecs,
      sub_ul,
      visible_col: 1..8,
      visible_row: 1..10,
      authenticated: owns_campaign?
    )
    @region_fills_by_pos = {}

    rogue_data = StellarObject
      .where(parsec_id: subsector_parsecs.select(:id), orbiting_id: nil)
      .where(type: %w[GasGiant Comet])
      .pluck(:parsec_id, :type)
    @rogues_by_pos = rogue_data.each_with_object({}) do |(pid, t), h|
      pos = parsec_id_to_pos[pid]
      next unless pos
      h[pos] ||= Set.new
      h[pos] << t
    end.transform_values do |types|
      ordered = []
      ordered << :gas_giant if types.include?('GasGiant')
      ordered << :comet     if types.include?('Comet')
      ordered
    end

    respond_to do |format|
      format.svg do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
      format.html do
        svg = Rails.cache.fetch(cache_key) { render_to_string('shared/hex_map', formats: [:svg], layout: false) }
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
    end
  end

  def clear
    Subsector.transaction do
      @subsector.clear
    end
    redirect_to subsector_path(@subsector), notice: 'Subsector cleared.'
  end


  # PATCH/PUT /subsectors/1 or /subsectors/1.json
  def update
    params_to_save = subsector_params.to_h
    build_yaml = params_to_save[:build]

    if build_yaml.blank?
      params_to_save[:build] = nil
    else
      validator = BuildConfigValidator.new(build_yaml)
      unless validator.valid?
        @subsector.assign_attributes(params_to_save)
        validator.errors.each { |e| @subsector.errors.add(:build, e) }
        respond_to do |format|
          format.html { render :edit, status: :unprocessable_entity }
          format.json { render json: @subsector.errors, status: :unprocessable_entity }
        end
        return
      end
      params_to_save[:build] = normalize_build_yaml(build_yaml)
    end

    respond_to do |format|
      if params_to_save.key?(:build) && params_to_save[:build] != @subsector.build
        params_to_save[:build_source] = 'homebrew'
      end

      if @subsector.update(params_to_save)
        format.html { redirect_to @subsector, notice: 'Subsector was successfully updated.', status: :see_other }
        format.json { render :show, status: :ok, location: @subsector }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @subsector.errors, status: :unprocessable_entity }
      end
    end
  end

  private

  def set_counts
    @star_system_count = @subsector.star_systems.count
    @rogue_count = @subsector.rogues.count
    @populated_system_count = @subsector.number_of_populated_star_systems
  end

  def set_subsector
    @subsector = Subsector.find(params.expect(:id))
  end

  def subsector_params
    params.expect(subsector: [:name, :x, :y, :player_notes, :referee_notes, :tag_list, :build, :language, :reference_url])
  end

  def populate_build_from_template!
    path = Rails.root.join('app', 'templates', 'subsectors', 'build_template.yml.erb')
    erb  = ERB.new(path.read)

    @subsector.build = erb.result_with_hash({})
  end

  def normalize_build_yaml(yaml_string)
    config = YAML.safe_load(yaml_string, permitted_classes: [], permitted_symbols: [], aliases: false)
    return yaml_string unless config.is_a?(Hash)

    config['type'] = config['type'].upcase if config['type'].is_a?(String)
    YAML.dump(config)
  end
end
