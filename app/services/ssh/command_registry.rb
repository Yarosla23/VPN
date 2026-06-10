module Ssh
  class CommandRegistry
    UUID_FORMAT = /\A[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/i
    SAFE_LABEL_FORMAT = /\A[a-zA-Z0-9._-]{1,64}\z/
    DEFAULT_WRAPPER = "/usr/local/sbin/andvpn-admin"

    COMMANDS = {
      health: [],
      metrics: [],
      awg_status: [],
      list_peers: [],
      list_xray_clients: [],
      create_peer: %i[uuid label],
      create_xray_client: %i[uuid label],
      install_xray: [],
      xray_diagnostics: [],
      xray_self_test: [ :uuid ],
      activate_peer: [ :uuid ],
      disable_peer: [ :uuid ],
      revoke_peer: [ :uuid ],
      render_config: [ :uuid ],
      bbr_status: [],
      xray_status: []
    }.freeze

    def self.build!(name, args = {}, vpn_server: nil)
      command_name = name.to_sym
      expected_args = COMMANDS.fetch(command_name) do
        raise ArgumentError, "Unknown SSH command: #{command_name}"
      end

      argv = [ wrapper_path(vpn_server), command_name.to_s ]
      expected_args.each do |arg_name|
        argv << validate_arg!(arg_name, args.fetch(arg_name))
      end
      argv
    end

    def self.wrapper_path(vpn_server = nil)
      vpn_server&.command_wrapper.presence || DEFAULT_WRAPPER
    end

    def self.validate_arg!(name, value)
      string = value.to_s

      case name
      when :uuid
        raise ArgumentError, "Invalid uuid" unless string.match?(UUID_FORMAT)
      when :label
        raise ArgumentError, "Invalid label" unless string.match?(SAFE_LABEL_FORMAT)
      else
        raise ArgumentError, "Unsupported argument: #{name}"
      end

      string
    end
  end
end
