# The login of a stage on a server. Guessing passwords is slowed down by
# address, not by account, so nobody can lock the player out.
class SessionsController < Devise::SessionsController
  # Counted here and not in the app's cache, which a test or a development
  # server may not have. One process serves the stage, so memory will do.
  ATTEMPTS = ActiveSupport::Cache::MemoryStore.new

  layout "login"

  rate_limit to: 10, within: 3.minutes, only: :create, store: ATTEMPTS,
    with: -> { render plain: "Zu viele Versuche. Warte ein paar Minuten.", status: :too_many_requests }
end
