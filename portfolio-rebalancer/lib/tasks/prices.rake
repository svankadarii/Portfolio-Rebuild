namespace :prices do
  desc "Refresh prices for all symbols currently held in active portfolios"
  task refresh_all: :environment do
    symbols = Holding
      .joins(:portfolio)
      .where(portfolios: { status: "active" })
      .distinct
      .pluck(:symbol)

    puts "Enqueueing price refresh for #{symbols.count} symbols..."
    symbols.each { |sym| PriceRefreshJob.perform_later(sym) }
    puts "Done."
  end

  desc "Refresh price for a single symbol (rake prices:refresh SYMBOL=VTI)"
  task refresh: :environment do
    symbol = ENV.fetch("SYMBOL") { abort "Usage: rake prices:refresh SYMBOL=VTI" }
    PriceRefreshJob.perform_now(symbol)
    puts "Refreshed #{symbol}"
  end
end
