module Api
  module V1
    class RebalancingSuggestionsController < ApplicationController
      before_action :set_suggestion, only: [:show, :update]

      def index
        portfolio = current_user.portfolios.find(params[:portfolio_id])
        suggestions, meta = paginate(portfolio.rebalancing_suggestions.recent)
        render json: {
          data: RebalancingSuggestionSerializer.new(suggestions).serializable_hash[:data],
          meta: meta
        }
      end

      def show
        render json: RebalancingSuggestionSerializer.new(@suggestion).serializable_hash
      end

      # PATCH — allows accepting, rejecting, or marking executed
      def update
        case params.dig(:rebalancing_suggestion, :status)
        when "accepted"  then @suggestion.accept!
        when "rejected"  then @suggestion.reject!
        when "executed"  then @suggestion.execute!
        else
          render json: { error: "Invalid status transition" }, status: :unprocessable_entity
          return
        end

        render json: RebalancingSuggestionSerializer.new(@suggestion).serializable_hash
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      private

      def set_suggestion
        @suggestion = RebalancingSuggestion
          .joins(:portfolio)
          .where(portfolios: { user_id: current_user.id })
          .find(params[:id])
      end
    end
  end
end
