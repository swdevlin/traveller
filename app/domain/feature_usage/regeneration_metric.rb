# Generated content a referee threw away and generated again, one row per
# kind, with how many unique things were regenerated and in how many
# campaigns. Regenerations against unique things shows whether referees reroll the
# same thing repeatedly until it suits them, or replace things once and move
# on. Every kind is listed, so unused ones show as zero.
class FeatureUsage::RegenerationMetric < FeatureUsage::BreakdownMetric
  EVENT = 'Regenerated content'

  STELLAR_OBJECT_CHARACTERISTICS = 'stellar_object_characteristics'
  STAR_SYSTEM = 'star_system'
  SUBSECTOR = 'subsector'
  ALL_SECTORS = 'all_sectors'

  KINDS = {
    STELLAR_OBJECT_CHARACTERISTICS => 'Stellar object characteristics',
    STAR_SYSTEM => 'Star system replaced',
    SUBSECTOR => 'Subsector regenerated',
    ALL_SECTORS => 'All sectors regenerated'
  }.freeze

  def title
    'Regeneration'
  end

  def event
    EVENT
  end

  def group_sql
    "ahoy_events.properties->>'regenerated'"
  end

  def item_label
    'Content'
  end

  def count_label
    'Regenerated'
  end

  def distinct_columns
    [DistinctColumn.new(:unique, 'Unique', 'record_id')]
  end

  # Headline tile on the admin dashboard.
  def totals
    { regenerations: total[:count] }
  end

  private

  def label_for(kind)
    KINDS.fetch(kind, kind)
  end

  def known_items
    KINDS.keys
  end
end
