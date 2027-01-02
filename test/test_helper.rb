ENV['RAILS_ENV'] ||= 'test'
require_relative '../config/environment'
require 'rails/test_help'
require 'webmock/minitest'
require 'openapi_first'

# Contract testing: every request/response made by an integration test is
# validated against the OpenAPI document bundled from openapi/. Requests to
# undocumented endpoints are ignored and coverage is reported, not enforced.
OpenapiFirst::Test.setup do |test|
  # The spec is relative to the `/c/{campaign_slug}/api` server URL.
  definition = OpenapiFirst.parse(OpenapiBundle.document) do |config|
    config.path = ->(req) { req.path.sub(%r{\A/c/[^/]+/api}, '') }
  end
  test.register(definition)
  test.ignore_unknown_requests = true
  test.report_coverage = :warn
end
OpenapiFirst::Test.observe(Rails.application)

# Parallel worker databases are created via a direct Ruby call to load_schema,
# bypassing rake hooks. Patch it here so shared_extensions is always created
# before schema.rb is loaded, in every database including worker databases.
module EnsureSharedExtensionsSchema
  def load_schema(db_config, format = ActiveRecord.schema_format, file = nil)
    ActiveRecord::Base.establish_connection(db_config)
    ActiveRecord::Base.connection.execute('CREATE SCHEMA IF NOT EXISTS shared_extensions')
    ActiveRecord::Base.connection.execute('CREATE EXTENSION IF NOT EXISTS pg_trgm WITH SCHEMA shared_extensions')
  rescue StandardError
    # schema/extension may already exist or not be needed — proceed regardless
  ensure
    super
  end
end
ActiveRecord::Tasks::DatabaseTasks.singleton_class.prepend(EnsureSharedExtensionsSchema)

require_relative '../db/seed_data/trade_codes'
require_relative 'test_helpers/session_test_helper'
require_relative 'test_helpers/authenticated_integration_test'
require_relative 'test_helpers/stub_new_helper'
require_relative 'test_helpers/survey_footer_assertions'
require_relative 'test_helpers/json_snapshot_assertions'
require_relative 'test_helpers/balkanised_world_helper'
require_relative 'test_helpers/planetary_body_defaults'

WebMock.disable_net_connect!(allow_localhost: true)

[Moon, TerrestrialPlanet, Planetoid].each { |klass| klass.include PlanetaryBodyDefaults }

class ActiveSupport::TestCase
  parallelize(workers: :number_of_processors)

  # Load the app once here, or every worker loads it again for itself: the build config schema alone takes seconds.
  # A run too small to be split between workers skips this.
  parallelize_before_fork { Rails.application.eager_load! }

  # Fixture ids are identical in every worker, so give each its own scratch directories.
  parallelize_setup do |worker|
    # The workers already use every core, so libvips must not start a thread per core in each of them.
    Vips.concurrency_set(1)
    SectorMapImage.root = Rails.root.join('tmp', 'test_workers', worker.to_s, 'storage')
    Admin::RulebooksController.upload_dir = Rails.root.join('tmp', 'test_workers', worker.to_s, 'rulebook_uploads')
  end

  # Ahoy skips bot-looking user agents, which includes the Rails test client's
  # default, so requests that should record a tracking event send these.
  BROWSER_HEADERS = { 'User-Agent' => 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 ' \
                                      '(KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36' }.freeze

  SAMPLE_SVG = '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="10"><rect width="20" height="10" fill="red"/></svg>'.freeze

  dupes = TRADE_CODES.group_by { |h| h[:code] }.select { |_k, v| v.size > 1 }.keys
  raise "Duplicate trade codes in TRADE_CODES: #{dupes.join(', ')}" if dupes.any?

  fixtures :all
end
