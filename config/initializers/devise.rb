# The login of a stage on a server: one account (User), a password and
# nothing by e-mail. Whether it is asked for at all is config.x.login.
Devise.setup do |config|
  require "devise/orm/active_record"

  # Never used: no module sends mail. Devise wants a sender all the same.
  config.mailer_sender = "robostage@localhost"

  config.case_insensitive_keys = [:email]
  config.strip_whitespace_keys = [:email]
  config.skip_session_storage = [:http_auth]
  config.stretches = Rails.env.test? ? 1 : 12

  # The one password guards the whole stage.
  config.password_length = 12..128
  config.email_regexp = /\A[^@\s]+@[^@\s]+\z/

  # "Stay logged in on this device" holds for a season of busking.
  config.remember_for = 3.months
  config.expire_all_remember_me_on_sign_out = true

  config.sign_out_via = :delete
  config.responder.error_status = :unprocessable_content
  config.responder.redirect_status = :see_other
end
