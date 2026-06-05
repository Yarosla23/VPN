class BotCommand < ApplicationRecord
  COMMAND_NAMES = %w[status load configs config config_qr].freeze

  enum :command_name, COMMAND_NAMES.index_with(&:itself), prefix: :command
  enum :status, {
    received: "received",
    processed: "processed",
    failed: "failed",
    rejected: "rejected"
  }, default: :received

  belongs_to :telegram_account, optional: true
  belongs_to :user, optional: true

  validates :telegram_chat_id, presence: true
  validates :received_at, presence: true
end
