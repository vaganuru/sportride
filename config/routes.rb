Rails.application.routes.draw do
  # Membership: sign up / sign in
  resource :registration, only: %i[new create]
  resource :session, only: %i[new create destroy]

  # Rider-facing
  resources :rides, only: %i[index show] do
    get :availability, on: :member          # JSON for the React booking widget
    resources :ride_requests, only: :create
  end
  resources :ride_requests, only: %i[index destroy], path: "my-rides" # destroy = cancel
  get "responsibilities", to: "pages#responsibilities"

  # Organizer area
  namespace :admin do
    root "dashboard#show"
    # Admin sign-in lives at /admin itself: signed-out visitors see the form there.
    resource :session, only: :create
    resources :rides do
      resources :ride_requests, only: %i[index update]
    end
    resources :rental_items, except: :show
    resources :users, only: %i[index show update] do
      member do
        patch :suspend
        patch :reactivate
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check

  root "rides#index"
end
