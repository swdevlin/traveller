require 'net/http'
require 'uri'
require 'json'
require 'yaml'
require 'vips'

class StarSystemsController < ApplicationController
  include ParentHex
  include HexMapBases
  include UrlTokenVerification
  include LinkModalSetup
  include HexMoveModal
  include SubwayMapRendering
  optional_authentication only: [:map, :jump_map]
  before_action :set_star_system, except: %i[index new create]
  before_action :set_form_context

  # GET /star_systems or /star_systems.json
  def index
    @star_systems = StarSystem.all
  end

  # GET /star_systems/1 or /star_systems/1.json or /star_systems/1.md
  def show
    @primary = @star_system.primary_star
    @orbiting_bodies = @star_system.orbiting_bodies
    @starmap_center = [@star_system.parsec.x, @star_system.parsec.y]
    @route_from_system = @star_system

    respond_to do |format|
      format.html
      format.json
      format.md do
        presenter = StarSystemMarkdownPresenter.new(@star_system, current_campaign)
        render plain: presenter.render, content_type: 'text/markdown'
      end
    end
  end

  # GET /star_systems/1/map.svg or .webp
  def map
    send_subway_map
  end

  # One-page PDF of the system for handing to players.
  def handout
    @handout = StarSystemHandout.new(@star_system, current_campaign, theme: helpers.current_theme, moons: map_moons_mode)
    svg = render_to_string('star_systems/handout', formats: [:svg], layout: false)
    track_handout FeatureUsage::HandoutsMetric::SYSTEM_OVERVIEW, star_system_id: @star_system.id

    send_data SvgPdf.render(SvgRasteriser.embed_images(svg, max_pixels: 192)),
              type: 'application/pdf',
              disposition: 'attachment',
              filename: @handout.filename
  end

  # GET /star_systems/1/survey_form.pdf: the IISS Class 0/I survey form (form 0421B-0I), filled in from the stars.
  # It reuses the handout's SVG template, which draws whatever primitives it is given.
  def survey_form
    @handout = StarSystemSurveyForm.new(@star_system, current_campaign, theme: helpers.current_theme)
    svg = render_to_string('star_systems/handout', formats: [:svg], layout: false)
    track_handout FeatureUsage::HandoutsMetric::SYSTEM_SURVEY_CLASS_0_I, star_system_id: @star_system.id

    send_data SvgPdf.render(svg), type: 'application/pdf', disposition: 'attachment', filename: @handout.filename
  end

  # GET /star_systems/1/class_ii_survey_form.pdf: the system survey handout, a landscape replacement for the IISS Class
  # II/III survey form (form 0421D-II.III) with the system schematic across the top and every star and world listed.
  def class_ii_survey_form
    @handout = StarSystemClassIiSurveyForm.new(@star_system, current_campaign, theme: helpers.current_theme,
                                                                                moons: map_moons_mode)
    svg = render_to_string('star_systems/handout', formats: [:svg], layout: false)
    track_handout FeatureUsage::HandoutsMetric::SYSTEM_SURVEY_CLASS_II_III, star_system_id: @star_system.id

    send_data SvgPdf.render(SvgRasteriser.embed_images(svg, max_pixels: 192)), type: 'application/pdf',
                                                                                disposition: 'attachment',
                                                                                filename: @handout.filename
  end

  def select_main_world
    @worlds = @star_system.stellar_objects.where.not(uwp: nil).where.not(type: 'Ring').order(:orbit_sequence)
  end

  def set_main_world
    if @star_system.update(main_world_id: params[:main_world_id].presence)
      redirect_to @star_system, status: :see_other
    else
      redirect_to @star_system, status: :see_other, alert: @star_system.errors.full_messages.to_sentence
    end
  end

  def edit_bases
    @facilities = Facility.order(:name)
    @current_ids = @star_system.facility_ids.to_set
  end

  def update_bases
    @star_system.facility_ids = params[:facility_ids]&.reject(&:blank?)&.map(&:to_i) || []
    redirect_to @star_system, status: :see_other
  end

  def replace
    @star_system.build = @star_system.build_config
  end

  def derive_build
    @derived_yaml = StarSystemBuildConfigExporter.new(@star_system).to_yaml
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to replace_star_system_path(@star_system) }
    end
  end

  # POST /star_systems/1/generate_maps
  def generate_maps
    bodies = @star_system.mappable_bodies_without_map.to_a
    bodies.each do |body|
      GeneratePlanetMapJob.enqueue(body, base_url: request.base_url)
      track_planet_map body, batch: true
    end

    notice = bodies.empty? ? 'No maps to generate.' : "#{helpers.pluralize(bodies.size, 'planet map')} queued."
    redirect_to star_system_path(@star_system), notice: notice
  end

  def do_replace
    if @star_system.locked?
      flash.now[:alert] = 'This star system is locked and cannot be replaced.'
      return render :replace, status: :unprocessable_entity
    end

    create_params = new_star_system_params
    payload, error, config_bases = generate_payload(create_params)

    if error
      flash.now[:alert] = error
      @star_system.build = create_params['build']
      return render :replace, status: :unprocessable_entity
    end

    StarSystemImporter.new.reimport!(@star_system, payload, config_bases: config_bases)
    create_rogues!(@star_system.parsec, @rogue_entries, replace: true)
    if create_params[:create_mode] == 'build_configuration'
      @star_system.update_column(:build_config, create_params['build'])
    end
    track_regeneration FeatureUsage::RegenerationMetric::STAR_SYSTEM, @star_system
    redirect_to @star_system, notice: 'Star system replaced.'
  rescue ActiveRecord::RecordInvalid => e
    flash.now[:alert] = e.message
    render :replace, status: :unprocessable_entity
  end

  def edit_trade_codes
    unless @star_system.main_world
      flash[:alert] = 'Select a main world before editing trade codes.'
      redirect_to @star_system, status: :see_other
      return
    end
    @trade_codes = TradeCode.order(:definition)
    @current_ids = @star_system.main_world.trade_code_ids.to_set
  end

  def update_trade_codes
    unless @star_system.main_world
      flash[:alert] = 'Select a main world before editing trade codes.'
      redirect_to @star_system, status: :see_other
      return
    end
    @star_system.main_world.trade_code_ids = params[:trade_code_ids]&.reject(&:blank?)&.map(&:to_i) || []
    redirect_to @star_system, status: :see_other
  end

  def assign_social_characteristics
    @governments = Government.order(:code)
    @law_levels = LawLevel.order(:code)
  end

  def apply_social_characteristics
    assigner = SocialCharacteristicsAssigner.new(@star_system, generator_service)
    result = assigner.assign(social_characteristics_params)
    if result.success?
      redirect_to @star_system, notice: 'Social characteristics assigned.', status: :see_other
    else
      flash[:alert] = result.errors.to_sentence
      redirect_to @star_system, status: :see_other
    end
  end

  def link_modal
    setup_link_modal_ivars
    render layout: false
  end

  def jump_map
    radius = jump_radius
    cache_key = jump_map_cache_key(radius)
    respond_to do |format|
      format.png do
        png = Rails.cache.fetch("jump_map_png/#{cache_key}") do
          build_jump_map_ivars(radius)
          svg = render_to_string('shared/hex_map', formats: [:svg], layout: false)
          SvgRasteriser.new(SvgRasteriser.embed_images(svg)).png
        end
        send_data png, type: 'image/png', disposition: 'inline'
      end
      format.svg do
        svg = Rails.cache.fetch("jump_map_svg/#{cache_key}") do
          build_jump_map_ivars(radius)
          render_to_string('shared/hex_map', formats: [:svg], layout: false)
        end
        send_data svg, type: 'image/svg+xml', disposition: 'inline'
      end
    end
  end

  def jump_map_modal
    @radius = jump_radius
    @zoom = jump_map_zoom(@radius)
    render layout: false
  end

  def quick_link
    jump_route = JumpRoute.find(params[:jump_route_id])
    target     = StarSystem.find(params[:to_system_id])
    link       = JumpRouteLink.new(
      jump_route: jump_route,
      from_star_system: @star_system,
      to_star_system: target
    )

    if link.save
      respond_to do |format|
        format.turbo_stream do
          setup_link_modal_ivars

          map_div_html = %(<div id="link-modal-map" class="mb-4 overflow-auto" data-controller="hex-stream"><div style="zoom: 0.75; line-height: 0;">#{@map_svg}</div></div>)
          streams = [
            turbo_stream.replace('link-modal-map',     html: map_div_html.html_safe),
            turbo_stream.replace('link-modal-systems', partial: 'star_systems/link_modal_systems'),
            turbo_stream.prepend("jump-route-links-#{@star_system.id}",
                                 partial: 'star_systems/jump_route_link_row',
                                 locals: { link: link, star_system_id: @star_system.id })
          ]

          parsec = @star_system.parsec
          subsector = parsec&.subsector
          if subsector
            embed_url = map_subsector_path(subsector, highlight: parsec.id, compact: true, t: Time.current.to_i)
            map_html = %(<object id="subsector-map" type="image/svg+xml" data="#{embed_url}" class="block h-full w-full" data-subsector-refresh-target="map">Subsector map</object>)
            streams << turbo_stream.replace('subsector-map', html: map_html.html_safe)
          end

          render turbo_stream: streams
        end
        format.html { redirect_to star_system_path(@star_system) }
      end
    else
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace('modal',
                                                    partial: 'shared/error_modal',
                                                    locals: { errors: link.errors.full_messages })
        end
        format.html { redirect_to star_system_path(@star_system) }
      end
    end
  end

  # GET /star_systems/new
  def new
    @star_system = StarSystem.new

    @star_system.parsec_id = @parsec.id if @parsec

    @return_to = request.referer
  end

  # GET /star_systems/1/edit
  def edit
    @travel_zones = TravelZone.ordered
  end

  # POST /star_systems or /star_systems.json
  def create
    create_params = new_star_system_params

    @star_system = case create_params[:create_mode]
    when 'empty'
      create_empty_star_system(create_params)
    when 'random'
      generate_random_star_system(create_params)
    when 'build_configuration'
      generate_build_configuration_star_system(create_params)
    else
      StarSystem.new.tap { |s| s.errors.add(:base, 'Invalid create mode') }
    end

    if @star_system.errors.any?
      if @star_system.errors[:base].any?
        message = @star_system.errors.full_messages_for(:base).to_sentence
        flash.now[:alert] = [flash.now[:alert], message].compact.join(' ')
      end

      @star_system.build = create_params[:build]
      return render :new, status: :unprocessable_entity
    end

    @star_system.update!(language: create_params[:language]) if create_params[:language].present?
    redirect_to @star_system, notice: 'Star system created.'
  end

  # PATCH/PUT /star_systems/1 or /star_systems/1.json
  def update
    respond_to do |format|
      if @star_system.update(star_system_edit_params)
        format.html { redirect_to @star_system, notice: 'Star system was successfully updated.', status: :see_other }
        format.json { render :show, status: :ok, location: @star_system }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @star_system.errors, status: :unprocessable_entity }
      end
    end
  end

  # GET /star_systems/1/move_modal
  def move_modal
    render_move_modal(@star_system, move_path: move_star_system_path(@star_system),
                                    modal_path: move_modal_star_system_path(@star_system), label: @star_system.name)
  end

  # GET /star_systems/1/advance_orbits_modal
  def advance_orbits_modal
    @orbit_advance = OrbitAdvance.new
  end

  # POST /star_systems/1/advance_orbits
  def advance_orbits
    @orbit_advance = OrbitAdvance.new(params.expect(orbit_advance: [:days]))
    return render :advance_orbits_modal, status: :unprocessable_entity unless @orbit_advance.valid?

    advancer = OrbitAdvancer.new(@star_system, days: @orbit_advance.days).call
    ahoy.track FeatureUsage::OrbitAdvancesMetric::EVENT, campaign_id: current_campaign.id,
                                                         star_system_id: @star_system.id, days: @orbit_advance.days
    notice = "Orbits advanced by #{helpers.pluralize(@orbit_advance.days, 'day')}: " \
             "#{helpers.pluralize(advancer.changes.size, 'body')} moved"
    notice += ", #{advancer.skipped.size} skipped (no period or position)" if advancer.skipped.any?
    redirect_to star_system_path(@star_system), notice: "#{notice}.", status: :see_other
  end

  # PATCH /star_systems/1/move
  def move
    result = hex_mover_for(@star_system).call
    flash_move_result(result, @star_system.name)
    redirect_to local_return_path || star_system_path(@star_system), status: :see_other
  end

  # DELETE /star_systems/1 or /star_systems/1.json
  def destroy
    subsector = @star_system.parsec.subsector
    @star_system.destroy!

    respond_to do |format|
      format.html { redirect_to subsector_path(subsector), notice: 'Star system was successfully destroyed.', status: :see_other }
      format.json { head :no_content }
    end
  end

  private

  def subway_map_cache_prefix = 'system_map'

  def subway_map_record = @star_system

  def subway_map_layout = nil

  # Use callbacks to share common setup or constraints between actions.
  def set_star_system
    @star_system = StarSystem.find(params.expect(:id))
  end

  def create_empty_star_system(params)
    spectral_type = params['primary_spectral_type']
    dwarf_type = %w[BD D].include?(spectral_type)
    brown_dwarf_type = Star::BROWN_DWARF_TYPES.include?(spectral_type)

    subtype_missing = !dwarf_type && params['primary_spectral_subtype'].blank?
    luminosity_missing = !dwarf_type && !brown_dwarf_type && params['primary_luminosity'].blank?

    if spectral_type.blank? || subtype_missing || luminosity_missing
      return StarSystem.new(star_system_params).tap do |so|
        so.errors.add(:base, 'Spectral type, subtype, and luminosity class must all be provided')
      end
    end

    primary = if dwarf_type
      { 'type' => spectral_type }
    elsif brown_dwarf_type
      { 'type' => "#{spectral_type}#{params['primary_spectral_subtype']}" }
    else
      {
        'type' => "#{spectral_type}#{params['primary_spectral_subtype']}",
        'class' => params['primary_luminosity']
      }
    end

    build_config = {
      'name' => params['name'],
      'counts' => {
        'gasGiants' => 0,
        'planetoidBelts' => 0,
        'terrestrialPlanets' => 0
      },
      'primary' => primary
    }.merge(sophont_check_options).merge(max_tech_level_options).merge(native_tech_level_options).merge(realistic_star_distribution_options)
      .merge(limited_main_world_eccentricity_options).merge(stellar_tidal_locking_options)
    result = generator_service.generate_star_system(build_config)

    unless result.success?
      return StarSystem.new(star_system_params).tap do |so|
        so.errors.add(:base, result.errors.to_sentence)
      end
    end
    payload = result.value

    importer = StarSystemImporter.new
    @parsec ||= Parsec.find(star_system_params[:parsec_id])
    importer.import!(@parsec, payload)
  rescue ActiveRecord::RecordInvalid => e
    e.record
  end

  def generate_build_configuration_star_system(params)
    build_yaml = params['build']
    validator = BuildConfigValidator.new(build_yaml)

    unless validator.valid_for_star_system?
      @build_errors = validator.errors
      return StarSystem.new(star_system_params).tap do |so|
        so.errors.add(:build, 'Invalid build specification')
      end
    end

    config =
      YAML.safe_load(
        build_yaml,
        permitted_classes: [Date, Time], # add more if you truly need them
        aliases: false
      ) || {}

    rogue_entries = config.delete('rogues')
    config_bases  = config['bases']
    BuildConfigValidator.convert_populated_government_types!(config['populated'])
    config.reverse_merge!(sophont_check_options)
    config.reverse_merge!(max_tech_level_options)
    config.reverse_merge!(native_tech_level_options)
    config.reverse_merge!(realistic_star_distribution_options)
    config.reverse_merge!(limited_main_world_eccentricity_options)
    config.reverse_merge!(stellar_tidal_locking_options)
    result = generator_service.generate_star_system(config)

    unless result.success?
      return StarSystem.new(star_system_params).tap do |so|
        so.errors.add(:base, result.errors.to_sentence)
      end
    end
    payload = result.value

    importer = StarSystemImporter.new
    @parsec ||= Parsec.find(star_system_params[:parsec_id])
    star_system = importer.import!(@parsec, payload, config_bases: config_bases)
    create_rogues!(@parsec, rogue_entries)
    star_system
  rescue ActiveRecord::RecordInvalid => e
    e.record

    StarSystem.new.tap { |s| s.errors.add(:base, 'Build configuration mode is not yet implemented') }
  end

  # A config without a rogues key leaves existing rogues alone; a config with
  # one (even an empty list) replaces them when replace: is set.
  def create_rogues!(parsec, entries, replace: false)
    return if entries.nil?

    parsec.rogues.destroy_all if replace

    builder = RogueObjectBuilder.new(generator_service: generator_service)
    failures = []
    Array(entries).compact.each do |entry|
      builder.build!(parsec, entry)
    rescue StandardError => e
      Rails.logger.error "Error creating rogue #{entry['type']}: #{e.message}"
      failures << (e.is_a?(RogueObjectBuilder::Error) ? e.message : "Could not create rogue '#{entry['type']}'")
    end

    flash[:alert] = "Some rogue objects could not be created: #{failures.to_sentence}" if failures.any?
  end

  def generate_random_star_system(params)
    build_config = {
      'name' => params['name']
    }.merge(sophont_check_options).merge(max_tech_level_options).merge(native_tech_level_options).merge(realistic_star_distribution_options)
      .merge(limited_main_world_eccentricity_options).merge(stellar_tidal_locking_options)
    result = generator_service.generate_star_system(build_config)

    unless result.success?
      return StarSystem.new(star_system_params).tap do |so|
        so.errors.add(:base, result.errors.to_sentence)
      end
    end
    payload = result.value

    importer = StarSystemImporter.new
    @parsec ||= Parsec.find(star_system_params[:parsec_id])
    importer.import!(@parsec, payload)
  rescue ActiveRecord::RecordInvalid => e
    e.record
  end

  def generate_payload(create_params)
    case create_params[:create_mode]
    when 'empty'
      spectral_type = create_params['primary_spectral_type']
      dwarf_type = %w[BD D].include?(spectral_type)
      brown_dwarf_type = Star::BROWN_DWARF_TYPES.include?(spectral_type)
      subtype_missing = !dwarf_type && create_params['primary_spectral_subtype'].blank?
      luminosity_missing = !dwarf_type && !brown_dwarf_type && create_params['primary_luminosity'].blank?
      if spectral_type.blank? || subtype_missing || luminosity_missing
        return [nil, 'Spectral type, subtype, and luminosity class must all be provided']
      end
      primary = if dwarf_type
        { 'type' => spectral_type }
      elsif brown_dwarf_type
        { 'type' => "#{spectral_type}#{create_params['primary_spectral_subtype']}" }
      else
        { 'type' => "#{spectral_type}#{create_params['primary_spectral_subtype']}", 'class' => create_params['primary_luminosity'] }
      end
      config = {
        'name'    => create_params['name'],
        'counts'  => { 'gasGiants' => 0, 'planetoidBelts' => 0, 'terrestrialPlanets' => 0 },
        'primary' => primary
      }.merge(sophont_check_options).merge(max_tech_level_options).merge(native_tech_level_options).merge(realistic_star_distribution_options)
        .merge(limited_main_world_eccentricity_options).merge(stellar_tidal_locking_options)
      result = generator_service.generate_star_system(config)
      result.success? ? [result.value, nil] : [nil, result.errors.to_sentence]

    when 'random'
      config = { 'name' => create_params['name'] }
      config['populated'] = true if create_params['populated'] == '1'
      config.merge!(sophont_check_options).merge!(max_tech_level_options).merge!(native_tech_level_options).merge!(realistic_star_distribution_options)
      config.merge!(limited_main_world_eccentricity_options)
      config.merge!(stellar_tidal_locking_options)
      result = generator_service.generate_star_system(config)
      result.success? ? [result.value, nil] : [nil, result.errors.to_sentence]

    when 'build_configuration'
      validator = BuildConfigValidator.new(create_params['build'])
      unless validator.valid_for_star_system?
        @build_errors = validator.errors
        return [nil, 'Invalid build specification']
      end
      config = YAML.safe_load(
        create_params['build'],
        permitted_classes: [Date, Time],
        aliases: false
      ) || {}
      @rogue_entries = config.delete('rogues')
      config_bases   = config['bases']
      BuildConfigValidator.convert_populated_government_types!(config['populated'])
      config.reverse_merge!(sophont_check_options)
      config.reverse_merge!(max_tech_level_options)
      config.reverse_merge!(native_tech_level_options)
      config.reverse_merge!(realistic_star_distribution_options)
      config.reverse_merge!(limited_main_world_eccentricity_options)
      config.reverse_merge!(stellar_tidal_locking_options)
      result = generator_service.generate_star_system(config)
      result.success? ? [result.value, nil, config_bases] : [nil, result.errors.to_sentence, config_bases]

    else
      [nil, 'Invalid create mode']
    end
  end

  def social_characteristics_params
    params.require(:social_characteristics).permit(
      :government_code,
      :law_level_code,
      :starport_code,
      :main_world_criteria,
      :allow_captive_government,
      :allegiance_id,
      population: [:min, :max],
      tech_level: [:min, :max]
    )
  end

  def star_system_edit_params
    params.expect(star_system: [:name, :player_notes, :referee_notes, :tag_list, :allegiance_id, :travel_zone_id, :survey_index, :locked, :known, :reference_url, :language])
  end

  def sophont_check_options
    value = current_campaign.sophont_check.presence || (current_campaign.charted_space? ? 'none' : 'standard')
    { 'sophontCheck' => value }
  end

  def max_tech_level_options
    { 'maxTechLevel' => current_campaign.max_tech_level_value }
  end

  def native_tech_level_options
    { 'nativeTechLevel' => current_campaign.native_tech_level? }
  end

  def realistic_star_distribution_options
    { 'realisticStarDistribution' => current_campaign.realistic_star_distribution? }
  end

  def limited_main_world_eccentricity_options
    { 'limitedMainWorldEccentricity' => current_campaign.limited_main_world_eccentricity? }
  end

  # Inherited from the sector being generated into; a parsec outside any sector uses the generator default.
  def stellar_tidal_locking_options
    parsec = @parsec || @star_system&.parsec || Parsec.find_by(id: star_system_params[:parsec_id])
    value = parsec&.sector&.effective_stellar_tidal_locking || StellarTidalLocking::GENERATOR_DEFAULT
    { StellarTidalLocking::YAML_KEY => value }
  end

  def new_star_system_params
    params.expect(star_system: [:name, :parsec_id, :create_mode, :build, :primary_spectral_type, :primary_spectral_subtype, :primary_luminosity, :populated, :language])
  end

  def star_system_params
    params.expect(star_system: [:name, :parsec_id, :player_notes, :referee_notes, :tag_list, :survey_index, :language])
  end

  def star_generator_params
    permitted = [:random_star]
    %w[primary primary_companion close close_companion near near_companion far far_companion].each do |prefix|
      permitted << "#{prefix}_enabled".to_sym unless prefix == 'primary'
      permitted << "#{prefix}_spectral_type".to_sym
      permitted << "#{prefix}_spectral_subtype".to_sym
      permitted << "#{prefix}_luminosity".to_sym
    end
    params.require(:star_system).permit(*permitted)
  end

  def star_generate_params_errors
    sp = star_generator_params

    # Validate primary star (required)
    error = validate_star_params(sp, 'primary', required: true)
    return error if error

    # Validate optional stars and their companions
    %w[close near far].each do |orbit|
      if sp["#{orbit}_enabled"] == '1'
        error = validate_star_params(sp, orbit, required: true)
        return error if error
      end

      if sp["#{orbit}_companion_enabled"] == '1'
        error = validate_star_params(sp, "#{orbit}_companion", required: true)
        return error if error
      end
    end

    # Validate primary companion
    if sp['primary_companion_enabled'] == '1'
      error = validate_star_params(sp, 'primary_companion', required: true)
      return error if error
    end

    nil
  end

  def spectral_type_valid(type)
    spectral_type_options.any? { |a| a.second == type }
  end

  def validate_star_params(sp, prefix, required: false)
    type_key = "#{prefix}_spectral_type"
    subtype_key = "#{prefix}_spectral_subtype"
    luminosity_key = "#{prefix}_luminosity"

    fields = { type_key => sp[type_key], subtype_key => sp[subtype_key], luminosity_key => sp[luminosity_key] }
    missing = fields.select { |_, v| v.blank? }.keys
    missing -= [luminosity_key] if Star::BROWN_DWARF_TYPES.include?(sp[type_key])

    if required && missing.any?
      label = prefix.titleize
      return "#{label}: spectral type, subtype, and luminosity must all be provided"
    end

    return nil if missing.size == 3 # All blank is OK for optional stars

    spectral_type = sp[type_key]

    luminosity = sp[luminosity_key]
    subtype = sp[subtype_key].to_i

    return "#{prefix.titleize}: #{spectral_type} not valid." unless spectral_type_valid(spectral_type)

    if %w[O M].include?(spectral_type) && luminosity == 'IV'
      return "#{prefix.titleize}: #{spectral_type} IV stars are not supported by the generator."
    end
    if %w[A F].include?(spectral_type) && luminosity == 'VI'
      return "#{prefix.titleize}: #{spectral_type} VI stars are not supported by the generator."
    end
    if spectral_type == 'K' && subtype >= 5 && luminosity == 'VI'
      return "#{prefix.titleize}: K#{subtype} VI stars are not supported by the generator."
    end

    nil
  end

  def spectral_type_options
    types = %w[O B A F G K M].map { |t| [t, t] }
    types << ['Brown Dwarf', 'BD']
    types << ['White Dwarf', 'D']
    types << ['L Dwarf', 'L']
    types << ['T Dwarf', 'T']
    types << ['Y Dwarf', 'Y']
  end

  def jump_radius
    params[:radius].to_i.clamp(1, 6)
  end

  def jump_map_zoom(radius)
    cols = radius * 2 + 1
    image_width = 60 + cols * 60
    [1.0, (500.0 / image_width)].min.round(2)
  end

  def jump_map_cache_key(radius)
    parsec = @star_system.parsec
    ulx = parsec.x - radius
    ulx -= 1 if ulx.odd?
    uly = parsec.y + radius
    cols = parsec.x + radius - ulx + 1
    rows = radius * 2 + 1

    x_range = ulx..(ulx + cols - 1)
    y_range = (uly - rows + 1)..uly

    viewport_parsec_ids = Parsec.where(x: x_range, y: y_range).pluck(:id)

    max_system_updated = StarSystem.where(parsec_id: viewport_parsec_ids).maximum(:updated_at)
    max_parsec_updated = Parsec.where(id: viewport_parsec_ids).maximum(:updated_at)
    region_parsec_max  = RegionParsec.where(parsec_id: viewport_parsec_ids).maximum(:updated_at)
    region_record_max  = Region.joins(:region_parsecs).where(region_parsecs: { parsec_id: viewport_parsec_ids }).maximum(:updated_at)
    region_max_updated = [region_parsec_max, region_record_max].compact.max

    auth_variant = owns_campaign? ? 'auth' : 'public'

    version = Digest::SHA256.hexdigest([
      max_system_updated.to_i,
      max_parsec_updated.to_i,
      region_max_updated.to_i,
      current_campaign.updated_at.to_i
    ].join('-'))

    "#{current_campaign.id}/#{@star_system.id}/r#{radius}/#{version}/#{auth_variant}"
  end

  def build_jump_map_ivars(radius)
    parsec = @star_system.parsec
    ulx = parsec.x - radius
    ulx -= 1 if ulx.odd?  # hex_center offsets even grid cols; ulx must be even so parity matches universal-x
    uly = parsec.y + radius
    @cols = parsec.x + radius - ulx + 1
    @rows = radius * 2 + 1
    @ul = Coordinate.new(ulx, uly)
    @highlight_pos = [parsec.x - ulx + 1, uly - parsec.y + 1]
    @show_map_links = false

    center_q, center_r, center_s = parsec.q, parsec.r, parsec.s

    # Build the set of valid grid positions within hex distance `radius`.
    # The rectangular bounding box contains corner cells at cube distance up to
    # 2*radius − 1, so we must clip at the hex ring boundary.
    valid_positions = Set.new
    (1..@cols).each do |col|
      (1..@rows).each do |row|
        wx = ulx + col - 1
        wy = uly - row + 1
        q  = wx
        r  = -wy - (wx >> 1)
        s  = -q - r
        dist = [(q - center_q).abs, (r - center_r).abs, (s - center_s).abs].max
        valid_positions.add([col, row]) if dist <= radius
      end
    end
    @valid_positions = valid_positions

    viewport_parsecs = Parsec.includes(:sector)
                             .where(x: ulx..(ulx + @cols - 1), y: (uly - @rows + 1)..uly)
                             .select { |p| [(p.q - center_q).abs, (p.r - center_r).abs, (p.s - center_s).abs].max <= radius }

    star_systems = StarSystem.where(parsec_id: viewport_parsecs.map(&:id))
                             .includes(:parsec, :allegiance, :travel_zone, stars: [], main_world: :trade_codes)
                             .load

    systems_by_parsec_id = star_systems.index_by(&:parsec_id)
    @parsecs_by_pos = {}
    @systems_by_pos = {}

    viewport_parsecs.each do |p|
      col = p.x - ulx + 1
      row = uly - p.y + 1
      @parsecs_by_pos[[col, row]] = { id: p.id, hex_code: p.hex_code, label: p.label, label_colour: p.label_colour }
      sys = systems_by_parsec_id[p.id]
      @systems_by_pos[[col, row]] = sys if sys
    end

    @region_fills_by_pos, @region_labels, @region_borders = helpers.regions_for_map(
      viewport_parsecs, @ul,
      visible_col: 1..@cols, visible_row: 1..@rows,
      authenticated: true
    )
    build_bases_data
  end

  def set_form_context
    if %w[edit update].include?(action_name)
      @submit_label = 'Update core'
      @form_url = star_system_path(@star_system)
    elsif %w[replace do_replace].include?(action_name)
      @submit_label = 'Replace star system'
      @form_url = do_replace_star_system_path(@star_system)
    else
      @submit_label = 'Add star system'
      @form_url =
        if request.path.include?('/parsecs/')
          parsec_star_systems_path(@parsec)
        else
          polymorphic_path([@subsector || @sector, :star_systems])
        end
    end

    @spectral_type_options = spectral_type_options

    @spectral_subtype_options = (0..9).map { |n| [n.to_s, n] }

    @luminosity_options = [
      ['0 (Hypergiant)', '0'],
      ['Ia (Luminous supergiant)', 'Ia'],
      ['Iab (Intermediate supergiant)', 'Iab'],
      ['Ib (Less luminous supergiant)', 'Ib'],
      ['II (Bright giant)', 'II'],
      ['III (Giant)', 'III'],
      ['IV (Subgiant)', 'IV'],
      ['V (Main sequence)', 'V'],
      ['VI (Subdwarf)', 'VI'],
      ['VII (White dwarf)', 'VII']
    ]
  end
end
