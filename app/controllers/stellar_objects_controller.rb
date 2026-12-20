class StellarObjectsController < ApplicationController
  include RecalculatesOrbitMechanics
  include HexMoveModal

  ALLOWED_STI_CLASSES = (StellarObject::STI_TYPES - ['Star']).to_h { |name| [name, name.constantize] }.freeze

  include UrlTokenVerification
  optional_authentication only: :map
  skip_before_action :verify_url_token, except: :map
  before_action :set_stellar_object, except: %i[index new create]

  # GET /stellar_objects or /stellar_objects.json
  def index
    @stellar_objects = StellarObject.all
  end

  # GET /stellar_objects/1 or /stellar_objects/1.json or /stellar_objects/1.md
  def show
    @starmap_center = if @stellar_object.parsec
      [@stellar_object.parsec.x, @stellar_object.parsec.y]
    else
      parsec = @stellar_object.orbiting.star_system.parsec
      [parsec.x, parsec.y]
    end
    @route_from_system = @stellar_object.parsec ? nil : @stellar_object.orbiting&.star_system

    if @stellar_object.is_a?(PlanetoidBelt)
      @planetoid_count = @stellar_object.significant_bodies.count
      scope = @stellar_object.listed_planetoids(significant_only: params[:significant_only].present?)
      @pagy, @planetoids = pagy(scope, limit: 10, params: request.query_parameters)
    elsif @stellar_object.is_a?(TerrestrialPlanet) || @stellar_object.is_a?(GasGiant)
      @moon_count = @stellar_object.moons.count
      scope = @stellar_object.moons_and_rings(significant_only: params[:significant_only].present?)
      @pagy, @moons = pagy(scope, limit: 10, params: request.query_parameters)
    end

    respond_to do |format|
      format.html
      format.json
      format.md do
        presenter = StellarObjectMarkdownPresenter.for(@stellar_object, current_campaign)
        render plain: presenter.render, content_type: 'text/markdown'
      end
    end
  end

  # GET /stellar_objects/new
  def new
    @stellar_object = StellarObject.new
  end

  # GET /stellar_objects/1/edit
  def edit
    @section = edit_section
  end

  # POST /stellar_objects or /stellar_objects.json
  def create
    @stellar_object = sti_class.new(stellar_object_params)

    respond_to do |format|
      if @stellar_object.save
        format.html { redirect_to stellar_object_url(@stellar_object), notice: "#{@stellar_object.type.underscore.humanize} was successfully created." }
        format.json { render :show, status: :created, location: @stellar_object }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @stellar_object.errors, status: :unprocessable_entity }
      end
    end
  end


  # PATCH/PUT /stellar_objects/1 or /stellar_objects/1.json
  def update
    respond_to do |format|
      if @stellar_object.update(stellar_object_params)
        recalculate_orbit_mechanics_if_needed(@stellar_object)
        format.html { redirect_to stellar_object_url(@stellar_object), notice: "#{@stellar_object.type.underscore.humanize} was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @stellar_object }
      else
        format.html do
          @section = edit_section
          render :edit, status: :unprocessable_entity
        end
        format.json { render json: @stellar_object.errors, status: :unprocessable_entity }
      end
    end
  end

  # GET /stellar_objects/1/moon_orbit_map_modal?significant_only=1
  def moon_orbit_map_modal
    return head :not_found unless @stellar_object.is_a?(TerrestrialPlanet) || @stellar_object.is_a?(GasGiant)

    @moon_map = MoonOrbitMap.new(@stellar_object, significant_only: params[:significant_only].present?,
                                                  theme: OrbitMapTheme.key_for(helpers.current_theme),
                                                  link_builder: ->(moon) { stellar_object_path(moon) })
    render layout: false
  end

  # GET /stellar_objects/1/moon_orbit_map.webp?significant_only=1
  def moon_orbit_map
    return head :not_found unless @stellar_object.is_a?(TerrestrialPlanet) || @stellar_object.is_a?(GasGiant)

    significant_only = params[:significant_only].present?
    theme = OrbitMapTheme.key_for(helpers.current_theme)
    # Moons and rings touch the planet they orbit when they change, so its cache version covers them.
    # Advancing orbits touches nothing, so the system's elapsed days are part of the key.
    key = ['moon_orbit_map', current_campaign.id, MoonOrbitMap::VERSION, theme, significant_only, @stellar_object.cache_key_with_version,
           @stellar_object.system_elapsed_days]
    webp = Rails.cache.fetch(key) do
      map = MoonOrbitMap.new(@stellar_object, significant_only: significant_only, theme: theme, inline_images: true)
      SvgRasteriser.webp(map.to_svg)
    end

    respond_to do |format|
      format.webp { send_data webp, type: 'image/webp', disposition: 'inline' }
    end
  end

  # GET /stellar_objects/1/daily_traffic
  def daily_traffic
    @frontier = false
    @traffic = DailyTrafficCalculator.new(
      importance: @stellar_object.importance,
      wtn:        @stellar_object.world_trade_number,
      frontier:   @frontier
    ).calculate
  end

  # POST /stellar_objects/1/generate_daily_traffic
  def generate_daily_traffic
    @frontier = params[:frontier] == '1'
    @traffic = DailyTrafficCalculator.new(
      importance: @stellar_object.importance,
      wtn:        @stellar_object.world_trade_number,
      frontier:   @frontier
    ).calculate
    render :daily_traffic
  end

  # POST /stellar_objects/1/regenerate_characteristics
  def regenerate_characteristics
    unless @stellar_object.is_a?(TerrestrialPlanet) || @stellar_object.is_a?(PlanetoidBelt)
      return redirect_to stellar_object_path(@stellar_object), alert: 'Characteristics can only be regenerated for terrestrial planets and planetoid belts.'
    end

    star = @stellar_object.orbiting
    unless star.is_a?(Star)
      return redirect_to stellar_object_path(@stellar_object), alert: 'Cannot regenerate characteristics for a rogue object without an orbiting star.'
    end

    result = generator_service.generate_from_uwp(
      uwp: @stellar_object.uwp,
      orbit: @stellar_object.orbit,
      star: { hzco: star.hzco, age: star.age, mass: star.mass, spread: star.spread },
      system: star.star_system&.generator_summary
    )

    unless result.success?
      return redirect_to stellar_object_path(@stellar_object), alert: result.errors.to_sentence
    end

    data = result.value

    ActiveRecord::Base.transaction do
      @stellar_object.assign_data_from_generator(data)
      @stellar_object.stellar_object_trade_codes.delete_all
      StellarObjectTradeCode.assign_from_codes!(@stellar_object, data['tradeCodes'])
      if @stellar_object.is_a?(TerrestrialPlanet)
        @stellar_object.moons.destroy_all
        @stellar_object.assign_moons(data['moons'])
      end
      if @stellar_object.is_a?(PlanetoidBelt)
        @stellar_object.significant_bodies.destroy_all
        Array(data['significantBodies']).each do |planetoid_data|
          planetoid = Planetoid.new
          planetoid.skip_import_callbacks = true
          planetoid.orbiting = @stellar_object.orbiting
          planetoid.assign_data_from_generator(planetoid_data)
          planetoid.planetoid_belt_id = @stellar_object.id
          planetoid.save!
          replace_factions(planetoid, planetoid_data)
        end
      end
      @stellar_object.save!
      replace_factions(@stellar_object, data)
    end

    # the UWP generator does not know orbit sequences, and assign_moons inserts without callbacks
    OrbitSequenceAssigner.new(star.star_system).assign! if star.star_system
    track_regeneration FeatureUsage::RegenerationMetric::STELLAR_OBJECT_CHARACTERISTICS, @stellar_object

    redirect_to stellar_object_path(@stellar_object), notice: 'Characteristics regenerated successfully.'
  rescue StandardError => e
    Rails.logger.error "regenerate_characteristics failed: #{e.class} - #{e.message}\n#{e.backtrace.first(5).join("\n")}"
    redirect_to stellar_object_path(@stellar_object), alert: 'Could not regenerate characteristics at this time.'
  end

  # GET /stellar_objects/1/map
  def map
    planet_map = @stellar_object.try(:planet_map)
    return head :not_found unless planet_map&.webp&.attached?

    extension = Mime::Type.lookup(planet_map.webp.content_type).symbol || :webp
    send_data planet_map.webp_data, type: planet_map.webp.content_type, disposition: 'inline',
                                    filename: @stellar_object.map_download_filename(extension)
  end

  # GET /stellar_objects/1/survey_form.pdf: the IISS Class IV survey of a terrestrial planet (form 0407F-IV PART P, with its
  # surface map if it has one), of a planetoid belt (form 0407K-IV PART P.B) or of a gas giant (adapted from Part P). It reuses the star system handout's SVG
  # template, which draws whatever primitives it is given.
  def survey_form
    form = survey_form_for(@stellar_object)
    unless form
      return redirect_to stellar_object_path(@stellar_object),
                         alert: 'A Class IV survey can only be printed for a terrestrial planet, a planetoid belt or a gas giant.'
    end

    svgs = form.pages.map do |page|
      @handout = page
      render_to_string('star_systems/handout', formats: [:svg], layout: false)
    end
    track_handout survey_form_kind_for(@stellar_object), star_system_id: @stellar_object.star_system_id,
                                                         stellar_object_id: @stellar_object.id

    send_data SvgPdf.render_pages(svgs), type: 'application/pdf', disposition: 'attachment', filename: form.filename
  end

  # POST /stellar_objects/1/generate_map
  def generate_map
    unless @stellar_object.try(:map_supported?)
      return redirect_to stellar_object_path(@stellar_object), alert: 'Maps can only be generated for terrestrial planets, planetoids and moons of size 1 or greater.'
    end

    rendered = map_service.render(map_payload)
    @stellar_object.store_map(rendered.svg)
    track_planet_map @stellar_object

    respond_to do |format|
      format.turbo_stream
    end
  rescue MapService::Error => e
    Rails.logger.error "generate_map failed: #{e.message}"
    @map_error = e.api_message || 'The map service is unavailable. Please try again later.'
    respond_to do |format|
      format.turbo_stream
    end
  rescue StandardError => e
    Rails.logger.error "generate_map failed: #{e.class} - #{e.message}\n#{e.backtrace.first(5).join("\n")}"
    @map_error = 'Could not generate the map at this time.'
    respond_to do |format|
      format.turbo_stream
    end
  end

  # POST /stellar_objects/1/upload_map
  def upload_map
    unless @stellar_object.try(:map_supported?)
      return redirect_to stellar_object_path(@stellar_object), alert: 'Maps can only be set for terrestrial planets, planetoids and moons of size 1 or greater.'
    end

    @map_error = @stellar_object.store_uploaded_map(params[:map_image])
    respond_to do |format|
      format.turbo_stream { render :generate_map }
    end
  end

  # DELETE /stellar_objects/1/clear_map
  def clear_map
    @stellar_object.try(:clear_map)
    respond_to do |format|
      format.turbo_stream { render :generate_map }
    end
  end

  # GET /stellar_objects/1/move_modal (rogues only)
  def move_modal
    return head :unprocessable_entity unless @stellar_object.parsec_id.present?

    render_move_modal(@stellar_object, move_path: move_stellar_object_path(@stellar_object),
                                       modal_path: move_modal_stellar_object_path(@stellar_object),
                                       label: @stellar_object.display_name)
  end

  # PATCH /stellar_objects/1/move (rogues only)
  def move
    return head :unprocessable_entity unless @stellar_object.parsec_id.present?

    result = hex_mover_for(@stellar_object).call
    flash_move_result(result, @stellar_object.display_name)
    redirect_to local_return_path || stellar_object_path(@stellar_object), status: :see_other
  end

  # DELETE /stellar_objects/1 or /stellar_objects/1.json
  def destroy
    type = @stellar_object.type.underscore.humanize

    @stellar_object.destroy!

    respond_to do |format|
      format.html { redirect_to request.referer, notice: "#{type} deleted.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Whitelisted edit section; unknown values (and orbital for rogues) fall back to general.
    def edit_section
      section = params[:section].to_s
      return 'general' unless @stellar_object.edit_sections.include?(section)
      return 'general' if section == 'orbital' && @stellar_object.orbiting.nil?

      section
    end

    # A generator too old to send factions leaves the world with those it had. The world also keeps its cities, so none of
    # them can be matched to a new nation.
    def replace_factions(world, data)
      return unless data.key?('balkanisation')

      FactionImporter.new(world.id, language: world.effective_language(current_campaign)).replace!(data['balkanisation'])
    end

    # The standard stellar object JSON, as served by the API.
    def map_payload
      json = render_to_string(partial: 'stellar_objects/stellar_object', formats: [:json],
                              locals: { stellar_object: @stellar_object })
      JSON.parse(json)
    end

    def survey_form_for(body)
      theme = helpers.current_theme
      case body
      when TerrestrialPlanet then WorldSurveyForm.new(body, current_campaign, theme: theme)
      when PlanetoidBelt then PlanetoidBeltSurveyForm.new(body, current_campaign, theme: theme)
      when GasGiant then GasGiantSurveyForm.new(body, current_campaign, theme: theme)
      end
    end

    def survey_form_kind_for(body)
      case body
      when TerrestrialPlanet then FeatureUsage::HandoutsMetric::CLASS_IV_TERRESTRIAL_PLANET
      when PlanetoidBelt then FeatureUsage::HandoutsMetric::CLASS_IV_PLANETOID_BELT
      when GasGiant then FeatureUsage::HandoutsMetric::CLASS_IV_GAS_GIANT
      end
    end

    def sti_class
      t = params.dig(:stellar_object, :type)
      ALLOWED_STI_CLASSES.fetch(t) { raise ActionController::BadRequest, 'Invalid type' }
    end

    # Use callbacks to share common setup or constraints between actions.
    def set_stellar_object
      @stellar_object = StellarObject.find(params.expect(:id))
    end

    # Only allow a list of trusted parameters through.
    def stellar_object_params
      permitted = params.require(:stellar_object).permit(*@stellar_object.class.permitted_params)
      if permitted[:data].present?
        permitted[:data] = (@stellar_object.data || {}).merge(permitted[:data].to_h)
      end
      permitted
    end
end
