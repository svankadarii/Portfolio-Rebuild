class CreateRebalancingSuggestions < ActiveRecord::Migration[7.1]
  def change
    create_table :rebalancing_suggestions do |t|
      t.references :portfolio, null: false, foreign_key: true

      # Snapshots stored as JSONB so we can replay history without joins
      t.jsonb   :current_allocation,  null: false, default: {}
      # { "VTI" => { pct: 45.2, value: 45200.0 }, ... }

      t.jsonb   :target_allocation,   null: false, default: {}
      # copy of portfolio.target_allocation at suggestion time

      t.decimal :drift,               precision: 8, scale: 4
      # largest single-asset drift from target (triggers threshold check)

      t.jsonb   :suggested_trades,    null: false, default: []
      # [{ symbol: "VTI", action: "buy", quantity: 12, estimated_cost: 2400.0 }, ...]

      t.jsonb   :tax_implications,    default: {}
      # { estimated_capital_gains: 1200.0, tax_year: 2024, notes: "..." }
      # Populated by TaxImplicationService using ACB data

      t.text    :ai_rationale
      # Claude's plain-English explanation of the suggestion

      t.string  :status, default: "pending"
      # pending | accepted | rejected | executed | expired

      t.datetime :expires_at
      # Suggestions are time-sensitive (prices change); expire after 24 h by default

      t.timestamps
    end

    add_index :rebalancing_suggestions, :portfolio_id
    add_index :rebalancing_suggestions, [:portfolio_id, :status]
    add_index :rebalancing_suggestions, :created_at
    add_index :rebalancing_suggestions, :current_allocation, using: :gin
    add_index :rebalancing_suggestions, :suggested_trades,   using: :gin
  end
end
