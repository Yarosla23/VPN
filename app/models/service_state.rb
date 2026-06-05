class ServiceState < ApplicationRecord
  SERVICE_NAMES = %w[amneziawg ssh xray x3ray firewall bbr].freeze

  enum :service_name, SERVICE_NAMES.index_with(&:itself)
  enum :status, {
    healthy: "healthy",
    degraded: "degraded",
    down: "down",
    unknown: "unknown"
  }, default: :unknown

  belongs_to :vpn_server

  validates :checked_at, presence: true
  validates :service_name, uniqueness: { scope: :vpn_server_id }

  def self.record!(vpn_server:, service_name:, status:, details: {}, checked_at: Time.current)
    state = find_or_initialize_by(vpn_server:, service_name:)
    state.update!(
      status:,
      details: details.presence || {},
      checked_at:
    )
    state
  end
end
