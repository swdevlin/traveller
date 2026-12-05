# The public help pages: each top-level template in app/views/help, other than
# the index and partials.
class HelpPage
  DIRECTORY = Rails.root.join('app', 'views', 'help')

  def self.all
    Dir.glob(DIRECTORY.join('*.html.erb'))
       .map { |f| File.basename(f, '.html.erb') }
       .reject { |name| name == 'index' || name.start_with?('_') }
       .sort
  end
end
