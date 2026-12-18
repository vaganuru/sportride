Rails.application.routes.draw do
  # Membership: sign up / sign in
  resource :registration, only: %i[new create]
  resource :session, only: %i[new create destroy]

  # Rider-facing
  resources :rides, only: %i[index show] do
    get :availability, on: :member          # JSON for the React booking widget
    resources :ride_requests, only: :create
    resources :reviews, only: %i[create destroy]
  end
  resources :ride_requests, only: %i[index destroy], path: "my-rides" # destroy = cancel
  get "responsibilities", to: "pages#responsibilities"
  get "offline", to: "pages#offline"
  resource :profile, only: %i[edit update]
  resources :notifications, only: %i[index show] do
    patch :read_all, on: :collection
  end

  # Installable app (PWA): web app manifest and service worker, rendered from app/views/pwa
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Organizer area
  namespace :admin do
    root "dashboard#show"
    # Admin sign-in lives at /admin itself: signed-out visitors see the form there.
    resource :session, only: :create
    resources :rides do
      resources :ride_requests, only: %i[index update]
      resources :check_ins, only: %i[index update]
      resource :reminder, only: :create
    end
    resources :reminders, only: :create
    resources :group_enquiries, only: %i[index update]
    resources :rental_items, except: :show
    resources :users, only: %i[index show update] do
      member do
        patch :suspend
        patch :reactivate
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check

  root "home#show"
  resources :group_enquiries, only: %i[new create], path: "private-rides"
end
