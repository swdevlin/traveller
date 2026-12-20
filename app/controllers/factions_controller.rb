# The factions of a balkanised world, and the nations in them. Every change refreshes the page, since a faction shows in
# several places: the world's tabs, its relationships, its nations and the cities in them.
class FactionsController < ApplicationController
  before_action :set_stellar_object, only: %i[new create generate]
  before_action :set_faction, only: %i[show edit update destroy host_starport]

  # GET /factions/1
  def show
    return if @faction.nation?

    @pagy, @nations = pagy(@faction.nations.largest_first, limit: 20, page_key: 'nations_page')
  end

  # GET /stellar_objects/1/factions/new, with a parent_id for a nation
  def new
    @faction = build_faction
  end

  # POST /stellar_objects/1/factions
  def create
    @faction = build_faction
    @faction.assign_attributes(faction_params)

    if @faction.save
      render_refresh
    else
      render :new, status: :unprocessable_entity
    end
  end

  # GET /factions/1/edit
  def edit
  end

  # PATCH/PUT /factions/1
  def update
    if @faction.update(faction_params)
      render_refresh
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # DELETE /factions/1
  def destroy
    @faction.destroy!
    render_refresh
  end

  # PATCH /factions/1/host_starport
  def host_starport
    return redirect_to faction_path(@faction), alert: 'Only a nation can host the starport.' unless @faction.nation?

    @faction.host_starport!
    redirect_back_or_to faction_path(@faction), notice: "#{@faction.display_name} now hosts the starport.", status: :see_other
  end

  # POST /stellar_objects/1/factions/generate
  def generate
    world_path = stellar_object_path(@stellar_object)
    unless @stellar_object.try(:balkanised?) && @stellar_object.factions.none?
      return redirect_to world_path, alert: 'Factions can only be generated for a balkanised world that has none.'
    end

    result = FactionGeneration.new(@stellar_object, generator_service, campaign: current_campaign).call
    return redirect_back_or_to world_path, alert: "#{result.errors.to_sentence}." unless result.success?

    redirect_back_or_to world_path, notice: 'Factions generated.', status: :see_other
  rescue SystemCallError, SocketError, Timeout::Error => e
    Rails.logger.error "generate factions failed: #{e.class} - #{e.message}"
    redirect_back_or_to world_path, alert: 'Cannot generate factions at this time.'
  end

  private
    def set_stellar_object
      @stellar_object = StellarObject.find(params[:stellar_object_id])
    end

    def set_faction
      @faction = Faction.find(params[:id])
      @stellar_object = @faction.stellar_object
    end

    def build_faction
      parent = @stellar_object.factions.blocs.find(params[:parent_id]) if params[:parent_id].present?
      @stellar_object.factions.new(parent: parent)
    end

    def faction_params
      params.expect(faction: @faction.editable_fields)
    end

    def render_refresh
      respond_to { |format| format.turbo_stream { render 'factions/refresh' } }
    end
end
