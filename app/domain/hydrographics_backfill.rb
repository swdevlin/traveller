# frozen_string_literal: true

# Brings the stored hydrographics of the current tenant into the generator's layout: a bare integer distribution
# becomes { roll, description, effect } (text from Hydrographics::DISTRIBUTIONS), dry worlds lose their distribution
# and geography, and every block gains geography and previousLiquid. Run it with `bin/rails hydrographics:backfill`.
#
# Each batch is a single statement, so it commits on its own and holds its row locks only briefly; the site keeps
# serving while it runs. A row already in the new layout converts to itself and is not written, so the backfill can be
# stopped and run again, and worlds generated while it runs are left alone. The systems that own converted rows are
# touched, as the star system detail cache is keyed on their updated_at.
class HydrographicsBackfill
  DEFAULT_BATCH_SIZE = 1_000

  def initialize(batch_size: DEFAULT_BATCH_SIZE)
    @batch_size = Integer(batch_size)
    raise ArgumentError, 'batch_size must be positive' unless @batch_size.positive?
  end

  # Yields { scanned:, converted: } after each batch, for progress. Returns the totals.
  def call
    totals = { scanned: 0, converted: 0 }
    last_id = 0
    loop do
      row = run_batch(last_id)
      break if row['last_id'].nil?

      last_id = row['last_id']
      totals[:scanned] += row['scanned']
      totals[:converted] += row['converted']
      yield totals.dup if block_given?
    end
    totals
  end

  private

  def connection = ActiveRecord::Base.connection

  # The statement writes, so it must not be answered from the query cache (an identical batch would return the
  # previous run's counts), and the cache is cleared after it so later reads see the converted rows.
  def run_batch(last_id)
    connection.uncached { connection.select_one(batch_sql(last_id)) }
  ensure
    connection.clear_query_cache
  end

  # src: the next batch of rows with hydrographics. conv: each block in the new layout. upd: writes only the rows
  # that change, and skips any whose hydrographics were saved by the app since src read them (Postgres re-checks the
  # WHERE against the newer row; the app writes the new layout itself). touched: refreshes the caches of their
  # systems. Data-modifying CTEs run whether or not they're read.
  def batch_sql(last_id)
    <<~SQL.squish
      WITH src AS (
        SELECT id, data -> 'hydrographics' AS h,
               CASE WHEN jsonb_typeof(data #> '{hydrographics,code}') = 'number'
                    THEN (data #>> '{hydrographics,code}')::numeric > 0 ELSE false END AS wet
        FROM stellar_objects
        WHERE id > #{Integer(last_id)} AND jsonb_typeof(data -> 'hydrographics') = 'object'
        ORDER BY id
        LIMIT #{@batch_size}
      ),
      conv AS (
        SELECT src.id, src.h,
               (src.h - 'distribution' - 'geography' - 'previousLiquid') || jsonb_build_object(
                 'distribution',
                   CASE
                     WHEN NOT src.wet THEN NULL
                     WHEN jsonb_typeof(src.h -> 'distribution') = 'object' THEN src.h -> 'distribution'
                     WHEN jsonb_typeof(src.h -> 'distribution') = 'number' THEN
                       (SELECT jsonb_build_object('roll', d.roll, 'description', d.description, 'effect', d.effect)
                        FROM (VALUES #{distribution_values}) AS d(roll, description, effect)
                        WHERE d.roll = (src.h ->> 'distribution')::numeric::int)
                   END,
                 'geography', CASE WHEN src.wet THEN src.h -> 'geography' END,
                 'previousLiquid', src.h -> 'previousLiquid'
               ) AS nh
        FROM src
      ),
      upd AS (
        UPDATE stellar_objects so
        SET data = jsonb_set(so.data, '{hydrographics}', conv.nh)
        FROM conv
        WHERE so.id = conv.id AND conv.nh IS DISTINCT FROM conv.h AND so.data -> 'hydrographics' = conv.h
        RETURNING so.star_system_id
      ),
      touched AS (
        UPDATE star_systems SET updated_at = NOW()
        WHERE id IN (SELECT star_system_id FROM upd)
      )
      SELECT (SELECT MAX(id) FROM src) AS last_id,
             (SELECT COUNT(*) FROM src)::int AS scanned,
             (SELECT COUNT(*) FROM upd)::int AS converted
    SQL
  end

  def distribution_values
    @distribution_values ||= Hydrographics::DISTRIBUTIONS.map do |roll, entry|
      "(#{roll}, #{connection.quote(entry[:description])}, #{connection.quote(entry[:effect])})"
    end.join(', ')
  end
end
