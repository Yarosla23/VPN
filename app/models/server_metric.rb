class ServerMetric < ApplicationRecord
  belongs_to :vpn_server

  scope :recent_first, -> { order(collected_at: :desc) }

  validates :cpu_usage, :load_average, presence: true
  validates :ram_used_mb, :ram_total_mb, :disk_used_mb, :disk_total_mb, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :network_rx_bytes, :network_tx_bytes, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :collected_at, presence: true
end
