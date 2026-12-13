# frozen_string_literal: true

# jbuilder ships a dependency tracker but does not register it, so template digests for .jbuilder views
# would miss the partials they render. StarSystemDetailCaching keys its cache on these digests.
ActiveSupport.on_load :action_view do
  require 'jbuilder/jbuilder_dependency_tracker'
  ActionView::DependencyTracker.register_tracker :jbuilder, Jbuilder::DependencyTracker
end
