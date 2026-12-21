# Whether the stage asks who is there. On a laptop it is the player's own and
# asks for nothing; on a server it stands in the open and lets in only who
# holds the account. LOGIN=1 or LOGIN=0 says otherwise.
Rails.application.config.x.login =
  ENV.fetch("LOGIN") { Rails.env.production? ? "1" : "0" } == "1"
