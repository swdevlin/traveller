# Times a referee advanced (or rewound) a star system's orbits from its advance
# orbits form, per campaign. Orbits moved automatically when a jump revisits a
# system are a campaign setting's side effect, not a referee action, and are not
# counted.
class FeatureUsage::OrbitAdvancesMetric < FeatureUsage::TableMetric
  EVENT = 'Advanced orbits'

  def title
    'Orbit advances'
  end

  def columns
    @columns ||= [FeatureUsage::Column.new(key: :orbit_advances, label: 'Advances', event: EVENT)]
  end
end
