class CreateUsers < ActiveRecord::Migration[7.1]
  def change
    create_table :users do |t|
      t.string :email,           null: false
      t.string :password_digest, null: false
      t.string :first_name
      t.string :last_name
      t.string :country_of_residence, default: "CA"  # drives tax rule selection
      t.jsonb  :preferences, default: {}              # UI/notification prefs
      t.datetime :last_login_at
      t.timestamps
    end

    add_index :users, :email, unique: true
    add_index :users, :created_at
  end
end
