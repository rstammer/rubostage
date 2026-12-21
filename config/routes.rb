Rails.application.routes.draw do
  get "up" => "rails/health#show", :as => :rails_health_check

  # A stage on a server greets a stranger at the door; the player, and
  # anyone on a laptop, walks straight in.
  constraints ->(request) { Rails.configuration.x.login && !request.env["warden"].authenticated?(:user) } do
    root "welcome#show", as: :front_door
  end
  root "songs#index"

  # One account, set on the server: nobody signs up or asks for a new password.
  devise_for :users, only: :sessions, path: "", controllers: {sessions: "sessions"},
    path_names: {sign_in: "login", sign_out: "logout"}

  resources :songs, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
    resource :playback, only: :create
    resource :command, only: :create
    resource :loop, only: :update
    resource :lyrics_focus, only: :update
    resource :arrangement, only: :create
    resource :code, only: :create
    resource :recording, only: [:create, :show]
    resources :messages, only: :create, controller: "song_messages"
    resources :changes, only: [], controller: "song_changes" do
      post :undo, on: :member
    end
    post :mcp, to: "mcp#create"
  end
  resource :playback, only: :destroy
  resource :sonic_pi, only: :create, controller: "sonic_pi"
  resource :controls, only: :show
  resource :transport, only: :show
  resource :settings, only: [:show, :update]
  resource :stream, only: :create
end
