class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable,
         :recoverable, :rememberable, :validatable

  enum :role, { admin: 0, operator: 1, viewer: 2 }, default: :viewer

  has_many :vpn_configs, dependent: :nullify
  has_many :audit_logs, dependent: :nullify
  has_many :bot_commands, dependent: :nullify
  has_one :telegram_account, dependent: :destroy

  validates :name, length: { maximum: 120 }
  validates :role, presence: true

  def active_for_authentication?
    super && active?
  end

  def inactive_message
    active? ? super : :inactive
  end
end
