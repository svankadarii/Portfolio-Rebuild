class ApplicationController < ActionController::API
  include Pagy::Backend

  before_action :authenticate_request!

  rescue_from ActiveRecord::RecordNotFound,    with: :not_found
  rescue_from ActiveRecord::RecordInvalid,     with: :unprocessable_entity
  rescue_from ActionController::ParameterMissing, with: :bad_request

  private

  def authenticate_request!
    token = bearer_token
    render_unauthorized("Missing Authorization header") and return if token.nil?

    decoded = JwtService.decode(token)
    if decoded.nil?
      render_unauthorized("Invalid or expired token")
    else
      @current_user = User.find_by(id: decoded[:user_id])
      render_unauthorized("User not found") unless @current_user
    end
  end

  def current_user
    @current_user
  end

  def bearer_token
    header = request.headers["Authorization"]
    header&.split(" ")&.last
  end

  # --- Error renderers ---

  def not_found(e)
    render json: { error: e.message }, status: :not_found
  end

  def unprocessable_entity(e)
    render json: { error: e.record.errors.full_messages }, status: :unprocessable_entity
  end

  def bad_request(e)
    render json: { error: e.message }, status: :bad_request
  end

  def render_unauthorized(message = "Unauthorized")
    render json: { error: message }, status: :unauthorized
  end

  # Pagy meta helper for consistent pagination envelope
  def paginate(collection)
    pagy, records = pagy(collection)
    [records, pagy_metadata(pagy)]
  end
end
