# frozen_string_literal: true

json.id user.id
json.username user.username
if user.shown_avatar.attached?
  json.avatar do
    json.partial! "api/v1/shared/file", record: user, attr: :shown_avatar
  end
end
