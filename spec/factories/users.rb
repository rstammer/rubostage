FactoryBot.define do
  factory :user do
    email { "player@example.com" }
    password { "a long enough secret" }
  end
end
