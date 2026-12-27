class ApplicationController < ActionController::Base
  prepend_before_action :set_current_campaign
  include Authentication
  # Included after Authentication so the session (and current_user) is
  # resolved before Ahoy records the visit's user_id.
  include Ahoy::Controller
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern
  include Pagy::Method
  include FoundryClient
  helper_method :pagy

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  after_action :track_campaign_page_view

  def default_url_options
    params[:campaign_slug].present? ? { campaign_slug: params[:campaign_slug] } : {}
  end

  private

  def set_current_campaign
    return if params[:campaign_slug].blank?

    @current_campaign = Campaign.find_by(slug: params[:campaign_slug])
    # A literal path, not root_path: default_url_options re-injects this very
    # request's (invalid) campaign_slug into any path helper, which would turn
    # this escape hatch into a self-redirect loop.
    return redirect_to '/' unless @current_campaign

    Current.campaign = @current_campaign
  end

  def current_campaign
    Current.campaign
  end
  helper_method :current_campaign

  def current_user
    Current.user
  end

  def track_campaign_page_view
    # A browser's Ahoy visit is created once (from the ahoy_visit cookie) and
    # keeps its user_id from that point on — Ahoy never revisits it. Without
    # this, a visit that started before sign-in (or before this ownership fix
    # shipped) stays permanently anonymous even once Current.user is correct.
    # authenticate is a no-op once the visit already has a user.
    ahoy.authenticate(current_user) if current_user

    # Foundry's requests are counted by what they do, and are not page views.
    return if Current.campaign.blank? || foundry_request?

    ahoy.track page_view_event_name, campaign_id: Current.campaign.id
  end

  # Overridden by controllers whose page loads should be counted separately
  # (the Elm starmap), so admin usage can be split by UI.
  def page_view_event_name
    'Viewed page'
  end

  # Records a handout or survey form download for the admin Handouts metric.
  # kind is one of FeatureUsage::HandoutsMetric::KINDS; subject identifies what
  # it was generated for, e.g. star_system_id: 1.
  def track_handout(kind, **subject)
    ahoy.track FeatureUsage::HandoutsMetric::EVENT, campaign_id: current_campaign.id, handout: kind, **subject
  end

  # Records generated content being replaced for the admin Regeneration metric.
  # kind is one of FeatureUsage::RegenerationMetric::KINDS; record is what was
  # regenerated, or nil when the regeneration spans the whole campaign.
  def track_regeneration(kind, record = nil)
    ahoy.track FeatureUsage::RegenerationMetric::EVENT, campaign_id: current_campaign.id, regenerated: kind,
                                                        record_id: record&.id
  end

  # Records a planet map being generated for the admin Planet maps metric.
  # batch is true when it was queued from a star system's generate maps action.
  def track_planet_map(stellar_object, batch: false)
    ahoy.track FeatureUsage::PlanetMapsMetric::EVENT, campaign_id: current_campaign.id,
                                                      stellar_object_id: stellar_object.id, batch: batch
  end

  # Only local paths are honoured, so a crafted return_to cannot redirect off-site.
  def local_return_path
    path = params[:return_to].to_s
    path if path.start_with?('/') && !path.start_with?('//') && !path.include?("\n")
  end

  def hex_mover_for(record)
    HexMover.new(record, parsec_id: params[:parsec_id], sector: Sector.kept.find_by(id: params[:sector_id]),
                         hex_code: params[:hex_code])
  end

  def flash_move_result(result, name)
    if result.success?
      flash[:notice] = "#{name} moved to #{result.parsec.sector.name} #{result.parsec.hex_code}."
    else
      flash[:alert] = "Could not move #{name}: #{result.error}"
    end
  end

  def generator_service
    GeneratorService.new(campaign: current_campaign)
  end

  def map_service
    MapService.new(campaign_id: current_campaign&.id)
  end
end
