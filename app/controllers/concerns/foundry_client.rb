# frozen_string_literal: true

# Recognises requests from the Foundry VTT module (mtu-foundry), to record its use for the admin metrics:
#   * the module's own requests carry X-MTU-Client: foundry/<module version>, and those that fetch a journal carry
#     X-MTU-Action: import or refresh;
#   * the embedded starmap, and what it loads, is known by its path (PlayerOnlyRequest). Its version is unknown.
#
# Anyone can send these, so they are for statistics only. Never decide access by them.
module FoundryClient
  extend ActiveSupport::Concern
  include PlayerOnlyRequest

  CLIENT_HEADER = 'X-MTU-Client'
  ACTION_HEADER = 'X-MTU-Action'
  CLIENT_FORMAT = %r{\Afoundry/(\d{1,4}(?:\.\d{1,4}){0,3})\z}

  JOURNAL_EVENTS = {
    'import' => FeatureUsage::Foundry::IMPORTED_EVENT,
    'refresh' => FeatureUsage::Foundry::REFRESHED_EVENT
  }.freeze

  private

  def foundry_request?
    player_only_request? || foundry_version.present?
  end

  def foundry_version
    request.headers[CLIENT_HEADER].to_s[CLIENT_FORMAT, 1]
  end

  # What marks an event as Foundry's; nothing for any other request.
  def foundry_properties
    return {} unless foundry_request?

    { client: FeatureUsage::Foundry::CLIENT, client_version: foundry_version }.compact
  end

  # After an action that fetches what a journal is made from. A request without the action header is part of something
  # already counted, such as each star system of a subsector.
  def track_foundry_journal
    event = JOURNAL_EVENTS[request.headers[ACTION_HEADER]]
    return unless event && foundry_request? && (response.successful? || response.status == 304)

    ahoy.track event, campaign_id: Current.campaign.id, content: controller_name.singularize, record_id: params[:id].to_i,
                      **foundry_properties
  end
end
