module TokenAuthenticatable
  extend ActiveSupport::Concern
  include PlayerOnlyRequest

  private

  def authenticated_by_token?
    return false if player_only_request?

    token = request.headers['Authorization']&.delete_prefix('Bearer ')
    token.present? && ActiveSupport::SecurityUtils.secure_compare(token, Current.campaign.api_token.to_s)
  end
end
