module Api
  module V1
    class TaxEventsController < ApplicationController
      def index
        portfolio = current_user.portfolios.find(params[:portfolio_id])
        scope = portfolio.tax_events.order(event_date: :desc)
        scope = scope.for_year(params[:tax_year].to_i) if params[:tax_year].present?
        scope = scope.where(event_type: params[:event_type]) if params[:event_type].present?

        events, meta = paginate(scope)
        render json: {
          data: TaxEventSerializer.new(events).serializable_hash[:data],
          meta: meta,
          summary: TaxSummaryService.new(portfolio, params[:tax_year]).call
        }
      end
    end
  end
end
