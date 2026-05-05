Rack::Attack.throttle("api/ip", limit: 300, period: 5.minutes) do |req|
  req.ip if req.path.start_with?("/api/")
end

Rack::Attack.throttle("auth/ip", limit: 10, period: 20.minutes) do |req|
  req.ip if req.path.start_with?("/api/v1/auth")
end

Rack::Attack.blocklist("block suspicious IPs") do |req|
  Rack::Attack::Fail2Ban.filter("fail2ban_#{req.ip}", maxretry: 5, findtime: 1.minute, bantime: 1.hour) do
    req.path.include?("/api/v1/auth") && req.post? &&
      (req.env["rack.attack.match_type"] == :throttle)
  end
end
