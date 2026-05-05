class CreatePriceHistories < ActiveRecord::Migration[7.1]
  def change
    create_table :price_histories do |t|
      t.string  :symbol,      null: false
      t.decimal :price,       precision: 15, scale: 6, null: false
      t.date    :price_date,  null: false
      t.string  :currency,    default: "CAD"
      t.string  :source                      # "yahoo_finance" | "tsx" | "manual"
      t.timestamps
    end

    # Unique constraint: one price record per symbol per day
    add_index :price_histories, [:symbol, :price_date], unique: true
    add_index :price_histories, :symbol
    add_index :price_histories, :price_date
    add_index :price_histories, :created_at
  end
end
