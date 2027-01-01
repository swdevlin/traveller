# frozen_string_literal: true

# The jobs still waiting to run for a campaign.
class QueuedCampaignJobs
  BATCH_SIZE = 500

  # Blocked jobs first, so that discarding a ready one cannot release a job already passed over.
  WAITING_EXECUTIONS = [SolidQueue::BlockedExecution, SolidQueue::ScheduledExecution, SolidQueue::ReadyExecution].freeze

  def initialize(schema_name)
    @schema_name = schema_name
  end

  # Leaves running jobs alone: the job deleting the campaign may be one of them.
  def discard_all
    return if @schema_name.blank?

    SolidQueue::Job.where(finished_at: nil)
                   .where("json_extract(arguments, '$.tenant') = ?", @schema_name)
                   .select(:id)
                   .find_in_batches(batch_size: BATCH_SIZE) do |jobs|
      WAITING_EXECUTIONS.each { |execution| execution.discard_all_from_jobs(jobs) }
    end
  end
end
