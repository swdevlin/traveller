# frozen_string_literal: true

# Ends a job quietly when its campaign, and so its schema, was deleted while it was queued or running.
#
# `discard_on` cannot do this: Apartment::ActiveJob switches to the job's schema before Active Job's own error handling
# starts, so a missing schema is raised outside it.
module SkipsDeletedCampaigns
  def perform_now
    super
  rescue Apartment::TenantNotFound, ActiveRecord::StatementInvalid => e
    raise unless campaign_deleted?

    logger.info("#{self.class.name} skipped: campaign schema #{@apartment_tenant} has been deleted (#{e.class})")
    nil
  end

  private

  def campaign_deleted?
    return false if @apartment_tenant.blank? || @apartment_tenant == Apartment.default_tenant

    !Campaign.exists?(schema_name: @apartment_tenant)
  end
end
