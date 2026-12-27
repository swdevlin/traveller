# frozen_string_literal: true

# Requests under /c/:campaign_slug/starmap/embed are always answered as an anonymous player, whoever sends them. The
# starmap embedded in another site (Foundry VTT) runs in the referee's own browser too, so its cookies may be present:
# the methods that identify the caller (session cookie or API token) find nobody when this is true.
#
# The marker is a route default (config/routes.rb), read from the path parameters so that no query or body parameter can
# set or clear it.
module PlayerOnlyRequest
  extend ActiveSupport::Concern

  private

  def player_only_request?
    request.path_parameters[:player_only] == true
  end
end
