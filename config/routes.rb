BetterAuthy::Engine.routes.draw do
  scope :auth, as: :auth do
    # Passwordless authentication
    resource :passwordless, only: [:new, :create], controller: "passwordless" do
      get :verify, on: :collection
    end

    # Sessions (sign out)
    delete :sign_out, to: "sessions#destroy", as: :sign_out
  end
end
