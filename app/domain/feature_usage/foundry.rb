# The events recorded for the Foundry VTT module. Each has the property client: 'foundry', and client_version when the
# request said it (see the FoundryClient controller concern). Rule searches are the same event as MTU's own, so the
# client property tells them apart.
module FeatureUsage::Foundry
  CLIENT = 'foundry'

  STARMAP_EVENT = 'Opened Foundry starmap'
  # A star, object, travel times or reference window (the property view), with the object_type of an object.
  WINDOW_EVENT = 'Opened Foundry window'
  IMPORTED_EVENT = 'Imported to Foundry'
  REFRESHED_EVENT = 'Refreshed in Foundry'
  SEARCHED_EVENT = 'Searched rules'

  USE_EVENTS = [STARMAP_EVENT, IMPORTED_EVENT, REFRESHED_EVENT, SEARCHED_EVENT].freeze

  PROPERTIES = { client: CLIENT }.freeze
  FILTER_SQL = "ahoy_events.properties @> '#{PROPERTIES.to_json}'".freeze
end
