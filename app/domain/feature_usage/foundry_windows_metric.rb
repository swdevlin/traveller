# Windows opened from the starmap in Foundry, and the reference search, one row per kind. An object's window is counted
# by the type of the object. Clicking something whose window is already open only brings it forward, and is not counted;
# reloading a window is.
class FeatureUsage::FoundryWindowsMetric < FeatureUsage::BreakdownMetric
  WINDOWS = {
    'star' => 'Orbit map',
    'TerrestrialPlanet' => 'Planet',
    'GasGiant' => 'Gas giant',
    'PlanetoidBelt' => 'Planetoid belt',
    'Planetoid' => 'Planetoid',
    'Moon' => 'Moon',
    'travel' => 'Travel times',
    'reference' => 'Reference'
  }.freeze

  # An object that MTU does not have, such as one replaced since the starmap was loaded.
  UNKNOWN_OBJECT = { 'object' => 'Unknown object' }.freeze

  def title
    'Foundry windows'
  end

  def event
    FeatureUsage::Foundry::WINDOW_EVENT
  end

  def group_sql
    "COALESCE(ahoy_events.properties->>'object_type', ahoy_events.properties->>'view')"
  end

  def item_label
    'Window'
  end

  def count_label
    'Opened'
  end

  private

  def label_for(window)
    WINDOWS[window] || UNKNOWN_OBJECT[window] || window.underscore.humanize
  end

  def known_items
    WINDOWS.keys
  end
end
