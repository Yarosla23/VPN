class TelegramAccount < ApplicationRecord
  belongs_to :user

  has_many :bot_commands, dependent: :nullify

  validates :telegram_id, presence: true, uniqueness: true
  validates :linked_at, presence: true
  validates :username, length: { maximum: 255 }, allow_blank: true
end
