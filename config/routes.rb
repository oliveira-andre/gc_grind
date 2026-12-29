Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # What a phone or a computer installs the app as (app/views/pwa/manifest.json.erb). The layout links to it, and it
  # is served without a profile: the browser fetches it without the cookie that says who is logged in.
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  root "characters#index"

  # Who is using the app: logging in (and out) with a username, and making a new profile.
  resource :session, only: %i[ new create destroy ]
  resources :profiles, only: :create

  resources :characters, only: %i[ show update ] do
    collection do
      # One dungeon for several characters at once: the ones named in ids.
      post "dungeons/:key", action: :mark_dungeon, as: :mark_dungeon
      # The whole board back in the order a new profile starts with.
      post "initial_order", action: :restore_order
    end
    member do
      patch "position", action: :move
      post "dungeons/:key/toggle", action: :toggle_dungeon, as: :toggle_dungeon
      post "titles/:key/toggle", action: :toggle_title, as: :toggle_title
    end
  end
  resources :pieces, only: [] do
    member do
      post "owned/toggle", action: :toggle_owned, as: :toggle_owned
      post "props/:key/toggle", action: :toggle_prop, as: :toggle_prop
    end
  end
  resources :resets, only: :create

  # The player's spreadsheet: choose the file (new), look at what it would change (create), then change it (apply).
  resource :import, only: %i[ new create ] do
    post :apply
  end
end
