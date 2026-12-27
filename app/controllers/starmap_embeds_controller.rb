# frozen_string_literal: true

# GET /c/:campaign_slug/starmap/embed
#
# The starmap for an iframe on another site, such as a referee's Foundry VTT server. It is the same page and Elm
# application as StarmapsController, with three differences:
#   * it ignores who is signed in. The route marks it and every endpoint it loads from as embedded (EmbeddedRequest). This
#     page is always a player's; what it loads is the referee's only with the campaign's API token;
#   * any site may frame it. That is safe only because of the first, and because it changes nothing: a site without the token
#     gets what anyone can see on the public starmap. Every other page keeps X-Frame-Options;
#   * the host chooses its theme, with ?theme= and then a message. The theme cookie is not read.
class StarmapEmbedsController < StarmapsController
  # Prepended so that it also applies to the response for an unknown campaign.
  prepend_before_action :allow_framing
  after_action :track_foundry_open

  HOST_VIEWS = %w[star object travel reference].freeze

  # With ?windows=1 the host says it shows a star, an object or travel times in a window of its own, so the starmap asks it to instead of
  # opening a modal. Such a window loads this page with ?view=, which shows only that. The host can open the reference search itself.
  # With ?search=host it also does that search, for a referee whose API key it has.
  # With ?referee=host it gives the page that key in a message when asked, and the map then shows what the referee may see.
  def show
    @forced_theme = ApplicationHelper::THEMES.key?(params[:theme]) ? params[:theme] : 'dark'
    super
    @starmap_flags.merge!(opensHostViews: params[:windows] == '1', hostSearches: params[:search] == 'host',
                          hostGivesKey: params[:referee] == 'host', hostView: host_view)
  end

  private

  def host_view
    return unless HOST_VIEWS.include?(params[:view])

    { view: params[:view], ref: params[:ref].to_s, x: params[:x].to_i, y: params[:y].to_i }
  end

  # A window of the host is not another look at the starmap.
  def track_foundry_open
    if host_view
      ahoy.track FeatureUsage::Foundry::WINDOW_EVENT, campaign_id: current_campaign.id, view: host_view[:view],
                                                      object_type: object_type, **foundry_properties
    else
      ahoy.track FeatureUsage::Foundry::STARMAP_EVENT, campaign_id: current_campaign.id, **foundry_properties
    end
  end

  # The type of the object that an object window shows; nil for the other windows.
  def object_type
    StellarObject.where(id: host_view[:ref]).pick(:type) if host_view[:view] == 'object'
  end

  def allow_framing
    response.headers.delete('X-Frame-Options')
  end

  # The usual redirect to the marketing page would be blocked in the frame.
  def set_current_campaign
    return super if Campaign.exists?(slug: params[:campaign_slug])

    render plain: 'Campaign not found', status: :not_found
  end

  def embedded? = true

  def api_base_url = "/c/#{params[:campaign_slug]}/starmap/embed/api"
end
