module Api
  module V1
    class HoldingsController < ApplicationController
      before_action :set_portfolio, only: [:index, :create]
      before_action :set_holding,   only: [:show, :update, :destroy]

      def index
        holdings = @portfolio.holdings.order(:symbol)
        render json: HoldingSerializer.new(holdings).serializable_hash
      end

      def show
        render json: HoldingSerializer.new(
          @holding,
          include: [:tax_events]
        ).serializable_hash
      end

      def create
        holding = @portfolio.holdings.build(holding_params)
        if holding.save
          @portfolio.refresh_total_value!
          render json: HoldingSerializer.new(holding).serializable_hash,
                 status: :created
        else
          render json: { errors: holding.errors.full_messages },
                 status: :unprocessable_entity
        end
      end

      def update
        if @holding.update(holding_params)
          @holding.portfolio.refresh_total_value!
          render json: HoldingSerializer.new(@holding).serializable_hash
        else
          render json: { errors: @holding.errors.full_messages },
                 status: :unprocessable_entity
        end
      end

      def destroy
        @holding.destroy!
        @holding.portfolio.refresh_total_value!
        render json: { message: "Holding removed" }
      end

      private

      def set_portfolio
        @portfolio = current_user.portfolios.find(params[:portfolio_id])
      end

      def set_holding
        # Shallow route — find via user's portfolios to prevent IDOR
        @holding = Holding.joins(:portfolio)
                          .where(portfolios: { user_id: current_user.id })
                          .find(params[:id])
      end

      def holding_params
        params.require(:holding).permit(
          :symbol, :security_name, :quantity, :purchase_price,
          :current_price, :acb, :asset_class, :account_type,
          :currency, :exchange, metadata: {}
        )
      end
    end
  end
end
