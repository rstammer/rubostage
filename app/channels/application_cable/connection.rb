module ApplicationCable
  # The pages follow the song over this connection. Where the stage asks
  # who is there, so does the connection.
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      return unless Rails.configuration.x.login

      self.current_user = env["warden"]&.user || reject_unauthorized_connection
    end
  end
end
