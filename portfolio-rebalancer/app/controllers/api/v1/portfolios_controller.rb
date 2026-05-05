module Api
  module V1
    class PortfoliosController < ApplicationController
      before_action :set_portfolio, only: [:show, :update, :destroy, :rebalance, :summary]

      def index
        portfolios, meta = paginate(current_user.portfolios.recent)
        render json: {
          data: PortfolioSerializer.new(portfolios).serializable_hash[:data],
          meta: meta
        }
      end

      def show
        render json: PortfolioSerializer.new(
          @portfolio,
          include: [:holdings]
        ).serializable_hash
      end

      def create
        portfolio = current_user.portfolios.build(portfolio_params)
        if portfolio.save
          render json: PortfolioSerializer.new(portfolio).serializable_hash,
                 status: :created
        else
          render json: { errors: portfolio.errors.full_messages },
                 status: :unprocessable_entity
        end
      end

      def update
        if @portfolio.update(portfolio_params)
          render json: PortfolioSerializer.new(@portfolio).serializable_hash
        else
          render json: { errors: @portfolio.errors.full_messages },
                 status: :unprocessable_entity
        end
      end

      def destroy
        @portfolio.update!(status: "archived")
        render json: { message: "Portfolio archived" }
      end

      # POST /api/v1/portfolios/:id/rebalance
      # Triggers AI-powered rebalancing via Anthropic + current prices
      def rebalance
        suggestion = RebalancingService.new(@portfolio).generate_suggestion
        render json: RebalancingSuggestionSerializer.new(suggestion).serializable_hash,
               status: :created
      rescue RebalancingService::InsufficientDataError => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      # GET /api/v1/portfolios/:id/summary
      def summary
        render json: PortfolioSummaryService.new(@portfolio).call
      end

      private

      def set_portfolio
        @portfolio = current_user.portfolios.find(params[:id])
      end

      def portfolio_params
        params.require(:portfolio).permit(
          :name, :currency, :status, :rebalance_threshold,
          target_allocation: {}  # permit arbitrary JSONB keys
        )
      end
    end
  end
end
