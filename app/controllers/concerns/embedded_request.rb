# frozen_string_literal: true

# Requests under /c/:campaign_slug/starmap/embed come from the starmap in another site (Foundry VTT). It runs in the
# referee's own browser, and any site may frame it, so the session cookie proves nothing about who asked for it: the methods
# that identify the user find nobody when this is true. Such a request is answered as for an anonymous player, unless it
# carries the campaign's API token, which only the referee can have given to the site.
#
# The marker is a route default (config/routes.rb), read from the path parameters so that no query or body parameter can
# set or clear it.
module EmbeddedRequest
  extend ActiveSupport::Concern

  private

  def embedded_request?
    request.path_parameters[:embedded] == true
  end
end
