# frozen_string_literal: true

# Compares a JSON document with a snapshot kept in test/fixtures/files/snapshots, so a change to a
# response's shape or values fails a test instead of passing unnoticed.
#
#   assert_json_snapshot 'starmap_hex', response.parsed_body
#
# When the change is intended, regenerate the snapshots and review their diff before committing:
#
#   UPDATE_SNAPSHOTS=1 bin/rails test test/controllers/starmap_data/hexes_controller_test.rb
module JsonSnapshotAssertions
  SNAPSHOT_DIR = Rails.root.join('test/fixtures/files/snapshots')

  def assert_json_snapshot(name, actual)
    path = SNAPSHOT_DIR.join("#{name}.json")
    json = "#{JSON.pretty_generate(actual)}\n"

    if ENV['UPDATE_SNAPSHOTS']
      FileUtils.mkdir_p(SNAPSHOT_DIR)
      path.write(json)
    end

    assert path.exist?, "No snapshot at #{path.relative_path_from(Rails.root)}: run with UPDATE_SNAPSHOTS=1 to write it"
    # Compared as text so a failure shows a line diff.
    assert_equal path.read, json, 'JSON differs from its snapshot (UPDATE_SNAPSHOTS=1 rewrites it if the change is intended)'
  end
end
