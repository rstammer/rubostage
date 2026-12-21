# The front door of a stage on a server: what robostage is, for whoever
# comes by, with the way in for the player and the way to the code for
# everyone else. Not a page of the stage itself: it asks for no login and
# turns no browser away.
class WelcomeController < ActionController::Base
  layout "welcome"

  def show
    @showcase = Showcase.new
  end
end
