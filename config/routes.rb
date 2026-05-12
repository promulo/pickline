# frozen_string_literal: true

Rails.application.routes.draw do
  resources :orders, only: %i[create]

  get "/health", to: ->(_env) { [ 200, { "Content-Type" => "application/json" }, [ '{"status":"ok"}' ] ] }
end
