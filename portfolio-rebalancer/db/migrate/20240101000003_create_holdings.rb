class CreateHoldings < ActiveRecord::Migration[7.1]
  def change
    create_table :holdings do |t|
      t.references :portfolio, null: false, foreign_key: true

      t.string  :symbol,        null: false   # e.g. "VTI", "AAPL"
      t.string  :security_name                # e.g. "Vanguard Total Stock Market ETF"
      t.decimal :quantity,      precision: 15, scale: 6, null: false
      t.decimal :purchase_price, precision: 15, scale: 6, null: false
      # purchase_price is the original cost per unit, used for ACB tracking

      t.decimal :current_price, precision: 15, scale: 6, default: 0.0
      t.decimal :acb,           precision: 15, scale: 6
      # Adjusted Cost Base per unit (Canadian tax concept)
      # ACB changes when new shares are purchased or a return-of-capital is received

      t.string  :asset_class
      # equities | fixed_income | cash | real_estate | commodities | crypto

      t.string  :account_type
      # TFSA | RRSP | FHSA | non_registered | RESP | LIRA
      # Account type determines tax treatment of gains/income

      t.string  :currency, default: "CAD"
      t.string  :exchange                     # TSX | NYSE | NASDAQ | etc.
      t.jsonb   :metadata, default: {}        # sector, country, MER, etc.

      t.timestamps
    end

    # Composite index: most queries filter holdings by portfolio then symbol
    add_index :holdings, [:portfolio_id, :symbol], unique: true
    add_index :holdings, :symbol
    add_index :holdings, :asset_class
    add_index :holdings, :account_type
    add_index :holdings, :created_at
  end
end
