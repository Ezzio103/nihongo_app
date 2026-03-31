Rails.application.routes.draw do
  root "dashboard#index"

  get "signup", to: "registrations#new"
  post "signup", to: "registrations#create"
  get "login", to: "sessions#new"
  post "login", to: "sessions#create"
  delete "logout", to: "sessions#destroy"

  # Dashboard
  get "dashboard", to: "dashboard#index"

  # Settings
  get "settings", to: "settings#edit", as: :edit_settings
  patch "settings", to: "settings#update", as: :settings

  # General note
  patch "general_note", to: "dashboard#update_general_note", as: :update_general_note
  get "general_note", to: "dashboard#show_general_note", as: :show_general_note

  resources :word_lists do
    member do
      post :import_excel
      get :export_excel
      get :flashcards
      get :quiz
      post :quiz_answer
      get :practice_translation
      get :review_session
      post :shuffle
      post :batch_ai_action
    end

    resources :words do
      member do
        patch :update_star
        patch :update_note
      end
    end
  end

  # AI endpoints
  post "ai/chat", to: "ai#chat", as: :ai_chat
  post "ai/explain", to: "ai#explain", as: :ai_explain
  post "ai/examples", to: "ai#examples", as: :ai_examples
  post "ai/template_note", to: "ai#template_note", as: :ai_template_note
  post "ai/translation_sentence", to: "ai#translation_sentence", as: :ai_translation_sentence
  post "ai/evaluate_translation", to: "ai#evaluate_translation", as: :ai_evaluate_translation
  post "ai/custom_prompt", to: "ai#custom_prompt", as: :ai_custom_prompt

  # Custom prompts management
  resources :custom_prompts, only: [:index, :create, :update, :destroy]

  # User API keys management
  resources :user_api_keys, only: [:index, :create, :update, :destroy]

  # Quiz customizations management
  resources :quiz_customizations do
    member do
      post :activate
    end
    collection do
      post :deactivate
    end
  end

  # Review customizations management
  resources :review_customizations do
    member do
      post :activate
    end
    collection do
      post :deactivate
    end
  end

  # Gemini sandbox độc lập để test API riêng
  get "gemini_sandbox", to: "gemini_sandbox#index", as: :gemini_sandbox
  post "gemini_sandbox/run", to: "gemini_sandbox#run", as: :gemini_sandbox_run

  # Search across all lists
  get "search", to: "words#search", as: :search_words

  # Health check
  get "up" => "rails/health#show", as: :rails_health_check
end
