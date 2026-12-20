class FactionRelationshipsController < ApplicationController
  before_action :set_stellar_object, only: %i[new create]
  before_action :set_relationship, only: %i[edit update destroy]

  # GET /stellar_objects/1/faction_relationships/new
  def new
    @relationship = FactionRelationship.new
  end

  # POST /stellar_objects/1/faction_relationships
  def create
    attributes = params.expect(faction_relationship: %i[faction_a_id faction_b_id code notes])
    blocs = @stellar_object.factions.blocs
    @relationship = FactionRelationship.new(attributes.except(:faction_a_id, :faction_b_id))
    @relationship.faction_a = blocs.find_by(id: attributes[:faction_a_id])
    @relationship.faction_b = blocs.find_by(id: attributes[:faction_b_id])

    if @relationship.save
      render_refresh
    else
      render :new, status: :unprocessable_entity
    end
  end

  # GET /faction_relationships/1/edit
  def edit
  end

  # PATCH/PUT /faction_relationships/1
  def update
    if @relationship.update(params.expect(faction_relationship: %i[code notes]))
      render_refresh
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # DELETE /faction_relationships/1
  def destroy
    @relationship.destroy!
    render_refresh
  end

  private
    def set_stellar_object
      @stellar_object = StellarObject.find(params[:stellar_object_id])
    end

    def set_relationship
      @relationship = FactionRelationship.find(params[:id])
      @stellar_object = @relationship.faction_a.stellar_object
    end

    def render_refresh
      respond_to { |format| format.turbo_stream { render 'factions/refresh' } }
    end
end
