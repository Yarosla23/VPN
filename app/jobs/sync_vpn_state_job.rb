class SyncVpnStateJob < ApplicationJob
  queue_as :default

  def perform(vpn_server_id)
    vpn_server = VpnServer.find(vpn_server_id)
    Vpn::ConfigSyncer.call(vpn_server:)
  end
end
