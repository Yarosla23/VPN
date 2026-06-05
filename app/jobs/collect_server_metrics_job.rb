class CollectServerMetricsJob < ApplicationJob
  queue_as :default

  def perform(vpn_server_id)
    vpn_server = VpnServer.find(vpn_server_id)
    Server::ObservabilityRefresher.call(vpn_server:)
  end
end
