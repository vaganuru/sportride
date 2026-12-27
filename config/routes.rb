Rails.application.routes.draw do
  # Membership: sign up / sign in
  resource :registration, only: %i[new create]
  resource :session, only: %i[new create destroy]
  get "verify-email", to: "email_verifications#new", as: :new_email_verification
  post "verify-email", to: "email_verifications#create"
  get "verify-email/:token", to: "email_verifications#show", as: :email_verification

  # Rider-facing
  resources :rides, only: %i[index show] do
    get :availability, on: :member          # JSON for the React booking widget
    resources :ride_requests, only: :create
    resources :reviews, only: %i[create destroy]
  end
  resources :ride_requests, only: %i[index destroy], path: "my-rides" do # destroy = cancel
    get :cancel, on: :member # refund preview before cancelling
    resource :insurance, only: %i[edit update], controller: "ride_insurances"
  end
  # Ride services: stays, food, mechanics, rentals, fuel, medical help, insurers.
  get "places", to: "places#index", as: :places_search
  resources :partners, only: %i[index new create], path: "services"
  # One-page booking slip; the token link is what goes to WhatsApp (works without signing in).
  get "slip/:token", to: "booking_slips#show", as: :booking_slip
  get "responsibilities", to: "pages#responsibilities"
  get "help", to: "pages#help", as: :help
  get "about", to: "pages#about", as: :about
  get "feedback", to: "feedback_responses#new", as: :new_feedback
  post "feedback", to: "feedback_responses#create", as: :feedback
  post "scheduled-tasks", to: "scheduled_tasks#create", as: :scheduled_tasks
  get "contact", to: "pages#contact", as: :contact
  get "privacy", to: "pages#privacy", as: :privacy
  get "terms", to: "pages#terms", as: :terms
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
    resources :cancellation_policies, except: :show
    resources :feedback_responses, only: :index, path: "feedback"
    resources :rides do
      member do
        post :postpone
        post :cancel_ride
        patch :announce
      end
      resources :ride_requests, only: %i[index update] do
        member do
          patch :mark_paid
          patch :mark_refunded
        end
      end
      resources :check_ins, only: %i[index update]
      resource :emergency_sheet, only: :show
      resource :reminder, only: :create
    end
    resources :reminders, only: :create
    resources :group_enquiries, only: %i[index show update] do
      patch :proposal, on: :member
    end
    resources :rental_items, except: :show
    resources :partners, except: :show do
      member do
        patch :approve
        patch :reject
      end
    end
    resources :ride_stops, only: %i[create destroy]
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

  # Rider photos and stories from past rides.
  get "stories", to: "stories#index", as: :stories

  # Private-ride crew: the invite link is the crew page.
  get "crew/:token", to: "crews#show", as: :crew
  scope "crew/:token", as: :crew do
    resource :request, controller: "group_enquiries", only: %i[edit update]
    resource :membership, controller: "crew_members", only: %i[new create edit update destroy]
    delete "members/:id", to: "crew_members#remove", as: :member
    post "members/:id/nudge", to: "crew_members#nudge", as: :nudge_member
    post "lead", to: "crew_members#make_lead", as: :make_lead
    patch "answer_by", to: "crew_dates#deadline", as: :answer_by
    resources :dates, controller: "crew_dates", only: %i[create destroy] do
      member do
        post :vote
        post :choose
      end
    end
    resources :messages, controller: "crew_messages", only: :create
    post "proposal/accept", to: "crew_proposals#accept", as: :accept_proposal
  end
end
