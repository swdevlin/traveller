# Handouts and survey forms generated, one row per kind, with how many
# distinct star systems and campaigns each was generated for. Generated against
# systems shows whether a kind is printed for a few systems or routinely as
# players reach new ones (e.g. many world surveys for one system's planets,
# or one main-world survey in each of many systems). Every kind is listed, so
# unused ones show as zero.
class FeatureUsage::HandoutsMetric < FeatureUsage::BreakdownMetric
  EVENT = 'Generated handout'

  SYSTEM_OVERVIEW = 'system_overview'
  SYSTEM_SURVEY_CLASS_0_I = 'system_survey_class_0_i'
  SYSTEM_SURVEY_CLASS_II_III = 'system_survey_class_ii_iii'
  CLASS_IV_TERRESTRIAL_PLANET = 'class_iv_terrestrial_planet'
  CLASS_IV_PLANETOID_BELT = 'class_iv_planetoid_belt'
  CLASS_IV_GAS_GIANT = 'class_iv_gas_giant'
  CLASS_IV_STAR = 'class_iv_star'

  KINDS = {
    SYSTEM_OVERVIEW => 'System Overview',
    SYSTEM_SURVEY_CLASS_0_I => 'System survey, Class 0/I',
    SYSTEM_SURVEY_CLASS_II_III => 'System survey, Class II/III',
    CLASS_IV_TERRESTRIAL_PLANET => 'Class IV survey, terrestrial planet',
    CLASS_IV_PLANETOID_BELT => 'Class IV survey, planetoid belt',
    CLASS_IV_GAS_GIANT => 'Class IV survey, gas giant',
    CLASS_IV_STAR => 'Class IV survey, star'
  }.freeze

  def title
    'Handouts'
  end

  def position
    3
  end

  def event
    EVENT
  end

  # Events from before handouts were distinguished by kind were all the
  # System Overview.
  def group_sql
    ActiveRecord::Base.sanitize_sql_array(["COALESCE(ahoy_events.properties->>'handout', ?)", SYSTEM_OVERVIEW])
  end

  def item_label
    'Handout'
  end

  def count_label
    'Generated'
  end

  def distinct_columns
    [DistinctColumn.new(:systems, 'Systems', 'star_system_id')]
  end

  # Headline tile on the admin dashboard.
  def totals
    { handouts: total[:count] }
  end

  private

  def label_for(kind)
    KINDS.fetch(kind, kind)
  end

  def known_items
    KINDS.keys
  end
end
