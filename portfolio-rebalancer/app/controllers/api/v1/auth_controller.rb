module Api
  module V1
    class AuthController < ApplicationController
      skip_before_action :authenticate_request!, only: [:register, :login]

      def register
        user = User.new(user_params)
        if user.save
          token = JwtService.encode(user_id: user.id)
          render json: {
            user:  UserSerializer.new(user).serializable_hash[:data][:attributes],
            token: token
          }, status: :created
        else
          render json: { errors: user.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def login
        user = User.find_by(email: params[:email]&.downcase&.strip)

        if user&.authenticate(params[:password])
          token = JwtService.encode(user_id: user.id)
          user.update_column(:last_login_at, Time.current)
          render json: {
            user:  UserSerializer.new(user).serializable_hash[:data][:attributes],
            token: token
          }
        else
          render json: { error: "Invalid email or password" }, status: :unauthorized
        end
      end

      def logout
        # JWT is stateless; client discards the token.
        # For true revocation, store tokens in Redis and check here.
        render json: { message: "Logged out successfully" }
      end

      private

      def user_params
        params.require(:user).permit(
          :email, :password, :password_confirmation,
          :first_name, :last_name, :country_of_residence
        )
      end
    end
  end
end
