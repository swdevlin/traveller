class Api::StellarObjectsController < Api::BaseController
  include Pagy::Method

  helper ApplicationHelper, StellarObjectsHelper

  before_action :parse_significant_only, only: %i[moons planetoids]

  def show
    authenticated_by_session?
    @stellar_object = StellarObject
                      .includes(:moons, :orbiting, :parsec, :allegiance, :tidal_lock_target)
                      .find_by(id: params[:id])
    render json: { error: 'stellar object not found' }, status: :not_found unless @stellar_object
  end

  def moons
    stellar_object = StellarObject.find_by(id: params[:id])
    return render json: { error: 'stellar object not found' }, status: :not_found unless stellar_object

    authenticated_by_session?
    return render json: { error: 'stellar object not found' }, status: :not_found unless player_visible_star_system?(stellar_object.star_system)

    scope = moons_scope(stellar_object)
    @parent_diameter_km = stellar_object.diameter
    @pagy, @moons = pagy(scope, limit: 10, params: request.query_parameters)
  end

  def planetoids
    stellar_object = StellarObject.find_by(id: params[:id])
    return render json: { error: 'stellar object not found' }, status: :not_found unless stellar_object

    authenticated_by_session?
    return render json: { error: 'stellar object not found' }, status: :not_found unless player_visible_star_system?(stellar_object.star_system)
    return render json: { error: 'stellar object not found' }, status: :not_found unless stellar_object.is_a?(PlanetoidBelt)

    scope = stellar_object.listed_planetoids(significant_only: @significant_only)
    @pagy, @planetoids = pagy(scope, limit: 10, params: request.query_parameters)
  end

  def cities
    stellar_object = StellarObject.find_by(id: params[:id])
    return render json: { error: 'stellar object not found' }, status: :not_found unless stellar_object

    authenticated_by_session?
    return render json: { error: 'stellar object not found' }, status: :not_found unless player_visible_star_system?(stellar_object.star_system)
    return render json: { error: 'stellar object not found' }, status: :not_found unless stellar_object.respond_to?(:cities)

    scope = stellar_object.cities.order(population: :desc)
    @pagy, @cities = pagy(scope, limit: 10, params: request.query_parameters)
  end

  # The nations of one faction of a balkanised world, largest first. The faction is named by its designation, such as II.
  def nations
    stellar_object = StellarObject.find_by(id: params[:id])
    return render json: { error: 'stellar object not found' }, status: :not_found unless stellar_object

    authenticated_by_session?
    return render json: { error: 'stellar object not found' }, status: :not_found unless player_visible_star_system?(stellar_object.star_system)
    return render json: { error: 'stellar object not found' }, status: :not_found unless stellar_object.respond_to?(:blocs)

    @faction = stellar_object.blocs.find { |bloc| bloc.designation == params[:designation] }
    return render json: { error: 'faction not found' }, status: :not_found unless @faction

    @pagy, @nations = pagy(@faction.nations.largest_first, limit: 10, params: request.query_parameters)
    @capitals = City.where(faction_id: @nations.map(&:id), capital_designation: FactionImporter::NATIONAL_CAPITAL)
                    .index_by(&:faction_id)
  end

  private

  # What the moons action pages through; the starmap's own controller narrows it.
  def moons_scope(stellar_object) = stellar_object.moons_and_rings(significant_only: @significant_only)

  def parse_significant_only
    @significant_only = boolean_param(:significant_only)
    return unless @significant_only == :invalid

    render json: { error: 'significant_only must be true, false, 1 or 0' }, status: :bad_request
  end

  def player_visible_star_system?(star_system)
    Current.referee_access? || (star_system.present? && (star_system.known? || star_system.survey_index >= 10))
  end
end
