class PriceRefreshJob < ApplicationJob
  queue_as :prices

  YAHOO_ENDPOINT = "https://query1.finance.yahoo.com/v8/finance/chart/%{symbol}"

  # Retry with exponential backoff on transient network failures
  retry_on HTTParty::ResponseError, wait: :polynomially_longer, attempts: 3
  retry_on Net::OpenTimeout,        wait: 5.seconds,            attempts: 3

  def perform(symbol)
    url      = format(YAHOO_ENDPOINT, symbol: symbol)
    response = HTTParty.get(url, headers: { "User-Agent" => "PortfolioRebalancer/1.0" })

    unless response.success?
      Rails.logger.warn("PriceRefreshJob: HTTP #{response.code} for #{symbol}")
      return
    end

    result  = response.parsed_response.dig("chart", "result", 0)
    return unless result

    price     = result.dig("meta", "regularMarketPrice")
    currency  = result.dig("meta", "currency") || "USD"

    return unless price&.positive?

    PriceHistory.upsert(
      {
        symbol:     symbol,
        price:      price,
        price_date: Date.current,
        currency:   currency,
        source:     "yahoo_finance",
        created_at: Time.current,
        updated_at: Time.current
      },
      unique_by: [:symbol, :price_date]
    )

    # Cascade updated price to all holdings of this symbol
    Holding.by_symbol(symbol).update_all(
      current_price: price,
      updated_at:    Time.current
    )

    Rails.logger.info("PriceRefreshJob: #{symbol} => #{price} #{currency}")
  end
end
