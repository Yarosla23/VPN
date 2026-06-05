class PingServerJob < ApplicationJob
  queue_as :default

  PING_TIMEOUT = 5

  def perform(vpn_server_id)
    vpn_server = VpnServer.find_by(id: vpn_server_id)
    return unless vpn_server
    return if vpn_server.disabled?

    Server::HealthChecker.call(vpn_server:, timeout: PING_TIMEOUT)
  end
end
