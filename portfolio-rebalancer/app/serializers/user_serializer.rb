class UserSerializer
  include JSONAPI::Serializer

  attributes :email, :first_name, :last_name, :country_of_residence,
             :preferences, :last_login_at, :created_at
end
