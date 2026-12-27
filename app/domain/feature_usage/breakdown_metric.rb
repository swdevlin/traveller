# Base for metrics that break one event down by a property, one row per value,
# with how many times each value occurred and how many distinct campaigns it
# occurred in. The count shows how much something is used; the campaigns show
# whether that is one campaign using it repeatedly or many campaigns using it.
# Subclasses can add columns counting distinct values of other event
# properties, or the events that meet a condition. Rendered with the generic table partial.
class FeatureUsage::BreakdownMetric < FeatureUsage::Metric
  abstract!

  Header = FeatureUsage::TableMetric::Header
  Cell = FeatureUsage::TableMetric::Cell

  # Counts distinct values of an event property, such as 'star_system_id'.
  # Record ids are only unique within a campaign's schema, so values are
  # counted per campaign: system 7 in two campaigns is two systems.
  DistinctColumn = Data.define(:key, :label, :property) do
    # NULL || text is NULL, so events without the property are not counted.
    def sql
      property_sql = ActiveRecord::Base.connection.quote(property)
      "COUNT(DISTINCT (ahoy_events.properties->>'campaign_id') || ':' || (ahoy_events.properties->>#{property_sql}))"
    end
  end

  # Counts the events that meet an SQL condition.
  ConditionColumn = Data.define(:key, :label, :condition) do
    def sql
      "COUNT(*) FILTER (WHERE #{condition})"
    end
  end

  def event
    raise NotImplementedError, "#{self.class} must define event"
  end

  # Override instead of `event` to break several events down together.
  def events
    [event]
  end

  # SQL condition that limits the events; none by default.
  def filter_sql
    'TRUE'
  end

  # SQL expression for the value each row groups by.
  def group_sql
    raise NotImplementedError, "#{self.class} must define group_sql"
  end

  def item_label
    raise NotImplementedError, "#{self.class} must define item_label"
  end

  def count_label
    raise NotImplementedError, "#{self.class} must define count_label"
  end

  # Columns between the count and campaigns; none by default.
  def extra_columns
    []
  end

  def to_partial_path
    'admin/metrics/table'
  end

  def headers
    [Header.new(item_label, false),
     Header.new(count_label, true),
     *extra_columns.map { |column| Header.new(column.label, true) },
     Header.new('Campaigns', true)]
  end

  # Most used first.
  def rows
    @rows ||= item_counts.sort_by { |item, counts| [-counts[:count], label_for(item)] }.map do |item, counts|
      [Cell.new(text: label_for(item)), *count_cells(counts)]
    end
  end

  def footer
    [Cell.new(text: 'Total'), *count_cells(total)]
  end

  def empty_message
    FeatureUsage::TableMetric::EMPTY_MESSAGE
  end

  private

  def label_for(item)
    item
  end

  def count_keys
    [:count, *extra_columns.map(&:key), :campaigns]
  end

  def count_cells(counts)
    count_keys.map { |key| Cell.new(text: counts[key], numeric: true) }
  end

  def counts_from(row)
    count_keys.to_h { |key| [key, row[key.to_s].to_i] }
  end

  # Items listed even when they have no events; none by default.
  def known_items
    []
  end

  # { item => { count:, <extra column keys>:, campaigns: } }
  def item_counts
    @item_counts ||= known_items.to_h { |item| [item, count_keys.index_with(0)] }.merge(
      select(group: group_sql).to_h { |row| [row['item'].to_s, counts_from(row)] }
    )
  end

  def total
    @total ||= counts_from(select.first)
  end

  def select(group: nil)
    item_column = group ? "#{group} AS item," : ''
    group_by = group ? 'GROUP BY 1' : ''
    time_filter = since ? 'AND ahoy_events.time >= :since' : ''

    ActiveRecord::Base.connection.select_all(
      Ahoy::Event.sanitize_sql_array([<<~SQL, { events: events, since: since }])
        SELECT #{item_column}
               COUNT(*) AS count,
               #{extra_columns_sql}
               COUNT(DISTINCT ahoy_events.properties->>'campaign_id') AS campaigns
        FROM ahoy_events
        WHERE ahoy_events.name IN (:events) AND #{filter_sql} #{time_filter}
        #{group_by}
      SQL
    ).to_a
  end

  def extra_columns_sql
    extra_columns.map { |column| "#{column.sql} AS #{ActiveRecord::Base.connection.quote_column_name(column.key)}," }.join("\n")
  end
end
