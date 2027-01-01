require 'test_helper'

class SkipsDeletedCampaignsTest < ActiveSupport::TestCase
  class ProbeJob < ApplicationJob
    cattr_accessor :error

    def perform = (raise error if error)
  end

  teardown { ProbeJob.error = nil }

  test 'a job whose campaign was deleted while it was queued ends quietly' do
    assert_nothing_raised { run_in('camp_gone') }
  end

  test 'a job whose schema is missing still fails when the campaign exists' do
    campaigns(:one).update_column(:schema_name, 'camp_broken')

    assert_raises(Apartment::TenantNotFound) { run_in('camp_broken') }
  end

  test 'a job outside any campaign still fails on a database error' do
    ProbeJob.error = ActiveRecord::StatementInvalid.new('relation does not exist')

    assert_raises(ActiveRecord::StatementInvalid) { run_in(Apartment.default_tenant) }
  end

  test 'a job whose campaign was deleted while it was running ends quietly' do
    ActiveRecord::Base.connection.execute('CREATE SCHEMA camp_going')
    ProbeJob.error = ActiveRecord::StatementInvalid.new('relation does not exist')

    assert_nothing_raised { run_in('camp_going') }
  end

  private

  # As a queue worker does it.
  def run_in(tenant) = ActiveJob::Base.execute(ProbeJob.new.serialize.merge('tenant' => tenant))
end
