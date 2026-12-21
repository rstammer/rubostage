namespace :login do
  desc "Open the account of a stage on a server, or give it a new password"
  task set: :environment do
    require "io/console"

    current = User.first&.email
    print current ? "E-Mail [#{current}]: " : "E-Mail: "
    email = $stdin.gets.to_s.strip.presence || current
    print "Passwort (mindestens #{Devise.password_length.min} Zeichen): "
    password = $stdin.noecho(&:gets).to_s.chomp
    puts

    User.keep(email: email, password: password)
    puts "Das Konto #{email} steht."
  rescue ActiveRecord::RecordInvalid => e
    abort "Nicht gespeichert: #{e.record.errors.full_messages.to_sentence}"
  end
end
