class PagesController < ApplicationController
  allow_unauthenticated_access

  def help
  end

  def responsibilities
  end

  # Shown by the service worker when there is no signal and the page isn't saved.
  def offline
  end
end
