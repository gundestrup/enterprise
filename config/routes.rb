# frozen_string_literal: true

Rails.application.routes.draw do
  root "recipes#index"

  # Devise routes with custom path prefix
  devise_for :users, path_prefix: "d", controllers: {
    registrations: "users/registrations"
  }

  # User management routes
  resources :users, only: [ :index, :show, :new, :create, :destroy ] do
    member do
      post :make_admin
      delete :remove_admin
      get :manage
    end
  end

  # Recipe-related routes
  resources :recipes do
    collection do
      get "search"
      # Recipes by their ingredients.
      get "find", to: "recipe_finders#show"
      get :deleted
      # Adds a recipe from pasted text.
      get "import", to: "recipe_imports#new"
      post "import", to: "recipe_imports#create"
      # The review page has this address; a reload or a change of language asks for it.
      get "import/preview", to: redirect("/recipes/import")
      post "import/preview", to: "recipe_imports#preview", as: :preview_import
    end
    member do
      patch :restore
    end
    resources :meals, only: %i[create edit update destroy]
  end

  # Other resources
  resources :units do
    collection do
      get :deleted
    end
    member do
      patch :restore
    end
  end
  resources :ingredients do
    collection do
      get :deleted
      get :pending
      get :similar
    end
    member do
      patch :approve
      patch :restore
    end
  end
  # Feed management
  resources :feeds, except: [ :show ] do
    member do
      patch :reposition
    end
  end

  # Admin namespace for maintenance tasks
  namespace :admin do
    root to: "dashboard#index"
    post "cleanup", to: "maintenance#cleanup", as: :cleanup
    post "truncate_logs", to: "maintenance#truncate_logs", as: :truncate_logs
    post "update_counters", to: "maintenance#update_counters", as: :update_counters
    post "regenerate_slugs", to: "maintenance#regenerate_slugs", as: :regenerate_slugs
    post "run_all_tasks", to: "maintenance#run_all", as: :run_all_tasks
    resource :site_setting, only: :update
    resources :api_keys, only: %i[index new create destroy]
  end

  namespace :api do
    namespace :v1 do
      resources :recipes, :categories, :ingredients, :units, only: %i[index show]
    end
  end

  # The errors that happened, for administrators (config/initializers/rails_error_dashboard.rb)
  mount RailsErrorDashboard::Engine => "/red"

  # Category management with soft delete support
  resources :categories do
    collection do
      get :deleted
    end
    member do
      patch :restore
    end
  end

  # Chooses the language by hand; the cookie it sets wins over Accept-Language.
  get "locale/:locale", to: "locales#show", as: :locale,
      constraints: { locale: Regexp.union(I18n.available_locales.map(&:to_s)) }

  get "sitemap.xml" => "sitemaps#show", defaults: { format: :xml }, as: :sitemap

  # Health check endpoint
  get "health" => "health#show"
  get "up" => "rails/health#show", :as => :rails_health_check

  # For API versioning (if needed in the future)
  # namespace :api do
  #   namespace :v1 do
  #     resources :resources
  #   end
  # end
end
