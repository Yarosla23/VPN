module Server
  class ScriptDeployer
    SCRIPT_SOURCE = Rails.root.join("server/scripts/andvpn-admin").freeze
    REMOTE_PATH   = "/usr/local/sbin/andvpn-admin"

    Result = Data.define(:success, :message) do
      def success? = success
    end

    def self.call(vpn_server:)
      new(vpn_server:).call
    end

    def initialize(vpn_server:)
      @vpn_server = vpn_server
      @ssh = Ssh::Client.new(vpn_server:)
    end

    def call
      unless @ssh.reachable?
        return Result.new(success: false, message: "SSH connection failed")
      end

      content = SCRIPT_SOURCE.read
      upload!(content)
      Result.new(success: true, message: "Script deployed to #{REMOTE_PATH}")
    rescue StandardError => e
      Result.new(success: false, message: "Deploy failed: #{e.message}")
    end

    private

    def upload!(content)
      Net::SSH.start(
        @vpn_server.host,
        @vpn_server.ssh_user,
        **ssh_options
      ) do |ssh|
        ssh.open_channel do |ch|
          ch.exec("cat > #{REMOTE_PATH}") do |ch2, success|
            raise "Failed to open remote write channel" unless success
            ch2.send_data(content)
            ch2.eof!
          end
        end
        ssh.loop
        ssh.exec!("chmod +x #{REMOTE_PATH}")
      end
    end

    def ssh_options
      opts = {
        port:             @vpn_server.ssh_port,
        use_agent:        false,
        keys:             [],
        non_interactive:  true,
        timeout:          15,
        verify_host_key:  @vpn_server.ssh_verify_host_key.to_sym
      }

      if @vpn_server.ssh_auth_method == :key
        opts[:key_data]      = [@vpn_server.ssh_private_key]
        opts[:auth_methods]  = %w[publickey]
      else
        opts[:password]      = @vpn_server.ssh_password
        opts[:auth_methods]  = %w[password]
      end

      opts
    end
  end
end
