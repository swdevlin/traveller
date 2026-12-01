# Planet, planetoid and moon surface maps generated, per campaign. Maps from a
# star system's "generate maps" batch are counted when queued; the job skips
# bodies that gained a map in the meantime, so the count can slightly exceed
# the maps actually stored. Uploaded maps are not generated and not counted.
class FeatureUsage::PlanetMapsMetric < FeatureUsage::TableMetric
  EVENT = 'Generated planet map'

  def title
    'Planet maps'
  end

  def columns
    @columns ||= [FeatureUsage::Column.new(key: :planet_maps, label: 'Generated', event: EVENT)]
  end
end
