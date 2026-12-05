class SitemapsController < ApplicationController
  allow_unauthenticated_access

  def show
    @help_pages = HelpPage.all
  end
end
