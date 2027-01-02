require 'test_helper'

class QueuedCampaignJobsTest < ActiveSupport::TestCase
  test 'discards the ready and scheduled jobs of the campaign only' do
    ready = create_job('camp_gone')
    scheduled = create_job('camp_gone', scheduled_at: 1.hour.from_now)
    other = create_job('camp_kept')

    QueuedCampaignJobs.new('camp_gone').discard_all

    assert_equal [other.id], SolidQueue::Job.where(id: [ready, scheduled, other]).pluck(:id)
    assert_equal [other.id], SolidQueue::ReadyExecution.where(job_id: [ready, other]).pluck(:job_id)
    assert_not SolidQueue::ScheduledExecution.exists?(job_id: scheduled.id)
  end

  test 'leaves a running job alone' do
    running = create_job('camp_gone')
    SolidQueue::ReadyExecution.where(job_id: running.id).delete_all
    worker = SolidQueue::Process.create!(kind: 'Worker', name: 'test-worker', pid: 1, last_heartbeat_at: Time.current)
    SolidQueue::ClaimedExecution.create!(job: running, process: worker)

    QueuedCampaignJobs.new('camp_gone').discard_all

    assert SolidQueue::Job.exists?(running.id)
  end

  test 'deleting a campaign discards its queued jobs' do
    campaign = campaigns(:two)
    campaign.update_column(:schema_name, 'camp_gone')
    job = create_job('camp_gone')

    campaign.destroy!

    assert_not SolidQueue::Job.exists?(job.id)
  end

  private

  def create_job(tenant, scheduled_at: nil)
    SolidQueue::Job.create!(
      queue_name: 'subsector_creation', class_name: 'GenerateSubsectorJob', scheduled_at: scheduled_at,
      arguments: { job_class: 'GenerateSubsectorJob', arguments: [1, ''], tenant: tenant }
    )
  end
end
