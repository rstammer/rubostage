# Whoever may onto the stage where it stands on a server. There is one
# stage, one Sonic Pi and one stream, so there is one account: nobody signs
# up, and a forgotten password is set anew on the server (bin/rails login:set).
class User < ApplicationRecord
  devise :database_authenticatable, :rememberable, :validatable

  # Opens the account, or changes the one there is.
  def self.keep(email:, password:)
    user = first || new
    user.update!(email: email, password: password)
    user
  end
end
