module Api
  module V1
    class PriceHistoriesController < ApplicationController
      skip_before_action :authenticate_request!, only: [:index, :show]

      def index
        scope = PriceHistory.all
        scope = scope.for_symbol(params[:symbol]) if params[:symbol].present?
        scope = scope.since(params[:since])        if params[:since].present?
        scope = scope.between(params[:from], params[:to]) if params[:from].present?
        scope = scope.order(price_date: :desc)

        histories, meta = paginate(scope)
        render json: {
          data: PriceHistorySerializer.new(histories).serializable_hash[:data],
          meta: meta
        }
      end

      def show
        history = PriceHistory.find(params[:id])
        render json: PriceHistorySerializer.new(history).serializable_hash
      end

      # POST /api/v1/price_histories/refresh
      # Enqueues a background job to pull fresh prices for a given symbol
      def refresh
        authenticate_request!  # manually authenticate since we skipped above
        symbol = params.require(:symbol).upcase
        PriceRefreshJob.perform_later(symbol)
        render json: { message: "Price refresh enqueued for #{symbol}" }
      end
    end
  end
end
