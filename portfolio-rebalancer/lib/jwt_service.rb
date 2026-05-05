require "jwt"

class JwtService
  SECRET = ENV.fetch("JWT_SECRET") { Rails.application.secret_key_base }
  ALGORITHM = "HS256"
  TTL = 24.hours.to_i  # seconds

  def self.encode(payload)
    payload = payload.merge(exp: TTL.seconds.from_now.to_i)
    JWT.encode(payload, SECRET, ALGORITHM)
  end

  def self.decode(token)
    decoded = JWT.decode(token, SECRET, true, algorithm: ALGORITHM)
    HashWithIndifferentAccess.new(decoded.first)
  rescue JWT::ExpiredSignature, JWT::DecodeError
    nil
  end
end
