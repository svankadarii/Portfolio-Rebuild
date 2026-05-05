class CreateTaxEvents < ActiveRecord::Migration[7.1]
  def change
    create_table :tax_events do |t|
      t.references :holding, null: false, foreign_key: true

      t.string  :event_type,    null: false
      # disposition | dividend | return_of_capital | superficial_loss
      # "disposition" = a sale that triggers capital gains/loss calc

      t.decimal :quantity,      precision: 15, scale: 6, null: false
      t.decimal :price,         precision: 15, scale: 6, null: false
      # price per unit at the time of the event

      t.decimal :proceeds,      precision: 15, scale: 2
      # quantity * price (pre-computed for reporting)

      t.decimal :acb_at_event,  precision: 15, scale: 6
      # snapshot of ACB per unit at the time of the event (immutable audit trail)

      t.decimal :capital_gain,  precision: 15, scale: 2
      # proceeds - (quantity * acb_at_event); negative = capital loss

      t.integer :tax_year,      null: false
      t.date    :event_date,    null: false

      t.boolean :superficial_loss, default: false
      # CRA superficial loss rule: repurchased within 30 days; loss is denied

      t.jsonb   :metadata, default: {}
      # FX rates, broker transaction IDs, notes, etc.

      t.timestamps
    end

    add_index :tax_events, :holding_id
    add_index :tax_events, [:holding_id, :tax_year]
    add_index :tax_events, :event_date
    add_index :tax_events, :tax_year
    add_index :tax_events, :event_type
    add_index :tax_events, :created_at
  end
end
