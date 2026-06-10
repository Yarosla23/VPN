class VpnServer < ApplicationRecord
  enum :vpn_type, { amneziawg: "amneziawg", xray: "xray" }, default: :amneziawg
  enum :status, {
    active: "active",
    degraded: "degraded",
    unreachable: "unreachable",
    disabled: "disabled"
  }, default: :active

  has_many :vpn_configs, dependent: :restrict_with_exception
  has_many :server_metrics, dependent: :delete_all
  has_many :service_states, dependent: :delete_all
  has_many :audit_logs, as: :auditable, dependent: :nullify
  has_many :vpn_bypass_rule_assignments, dependent: :delete_all
  has_many :vpn_bypass_rules, through: :vpn_bypass_rule_assignments

  validates :name, :host, :ssh_user, presence: true
  validates :name, length: { maximum: 120 }
  validates :host, uniqueness: true, length: { maximum: 255 }
  validates :ssh_port, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 65_535 }
  validate :ssh_auth_present, on: :create

  SSH_VERIFY_HOST_KEY_OPTIONS = %w[never accept_new always].freeze

  def latest_metric
    server_metrics.recent_first.first
  end

  def ssh_auth_method
    ssh_private_key.present? ? :key : :password
  end

  def ssh_masked_password
    return nil if ssh_password.blank?

    "#{ssh_password[0..1]}#{"*" * [ ssh_password.length - 2, 6 ].min}"
  end

  def vpn_bypass_cidrs
    vpn_bypass_rules.enabled.ordered.pluck(:cidrs).flatten.compact_blank
  end

  def vpn_bypass_domains
    vpn_bypass_rules.enabled.ordered.pluck(:domains).flatten.compact_blank
  end

  private

  def ssh_auth_present
    return if ssh_password.present? || ssh_private_key.present?

    errors.add(:base, :ssh_auth_required)
  end
end
