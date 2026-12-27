# frozen_string_literal: true

# GET /c/:campaign_slug/starmap/embed/referee
#
# The embedded starmap asks this once, with the API token that its host gave it, before it starts. The page itself was
# loaded without the token, so this says whether the token is good and gives what the page leaves out for a player.
class StarmapData::RefereesController < Api::BaseController
  def show
    return render json: { error: 'Unauthorised' }, status: :unauthorized unless Current.referee_access?

    render json: { tag_options: Tag.names.map { |name| { code: name, name: name } } }
  end
end
