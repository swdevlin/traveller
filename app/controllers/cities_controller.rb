class CitiesController < ApplicationController
  before_action :set_stellar_object, only: %i[index new create]
  before_action :set_city, only: %i[edit update destroy]

  # The cities table's turbo frame; its pagination links load pages from here.
  # GET /stellar_objects/1/cities
  def index
    render partial: 'cities/cities_table', locals: { stellar_object: @stellar_object }
  end

  # GET /stellar_objects/1/cities/new
  def new
    @city = @stellar_object.cities.new
  end

  # The database keeps the stellar object's major city totals in step with its cities, so
  # the in-memory object is reloaded before the streams render it.
  # POST /stellar_objects/1/cities
  def create
    @city = @stellar_object.cities.new(city_params)

    if @city.save
      @stellar_object.reload
      respond_to { |format| format.turbo_stream }
    else
      render :new, status: :unprocessable_entity
    end
  end

  # GET /cities/1/edit
  def edit
  end

  # PATCH/PUT /cities/1
  def update
    @stellar_object = @city.stellar_object

    if @city.update(city_params)
      @stellar_object.reload
      respond_to { |format| format.turbo_stream }
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # DELETE /cities/1
  def destroy
    @stellar_object = @city.stellar_object
    @city.destroy!
    @stellar_object.reload

    respond_to { |format| format.turbo_stream }
  end

  private
    def set_stellar_object
      @stellar_object = StellarObject.find(params[:stellar_object_id])
    end

    def set_city
      @city = City.find(params[:id])
    end

    def city_params
      params.expect(city: [:name, :language, :population, :city_type, :capital_designation, :faction_id])
    end
end
