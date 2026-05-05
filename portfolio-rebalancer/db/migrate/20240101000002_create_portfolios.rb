class CreatePortfolios < ActiveRecord::Migration[7.1]
  def change
    create_table :portfolios do |t|
      t.references :user, null: false, foreign_key: true

      t.string  :name,               null: false
      t.jsonb   :target_allocation,  null: false, default: {}
      # e.g. { "equities" => 60, "bonds" => 30, "cash" => 10 }
      # or at symbol level: { "VTI" => 40, "BND" => 30, ... }

      t.decimal :total_value,        precision: 15, scale: 2, default: 0.0
      t.string  :currency,           default: "CAD"
      t.string  :status,             default: "active"
      # active | archived | rebalancing

      t.decimal :rebalance_threshold, precision: 5, scale: 2, default: 5.0
      # drift % that triggers a rebalancing suggestion

      t.datetime :last_rebalanced_at
      t.timestamps
    end

    add_index :portfolios, :user_id
    add_index :portfolios, [:user_id, :status]
    add_index :portfolios, :created_at
    add_index :portfolios, :target_allocation, using: :gin  # fast JSONB queries
  end
end
