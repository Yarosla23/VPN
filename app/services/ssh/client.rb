require "net/ssh"
require "shellwords"
require "timeout"

module Ssh
  class Client
    DEFAULT_TIMEOUT = 15

    def initialize(vpn_server:, timeout: DEFAULT_TIMEOUT)
      @vpn_server = vpn_server
      @timeout = timeout
    end

    # Returns true if SSH connection succeeds (server reachable), false otherwise.
    def reachable?
      Timeout.timeout(@timeout) do
        Net::SSH.start(@vpn_server.host, @vpn_server.ssh_user, **ssh_options) { true }
      end
    rescue StandardError
      false
    end

    def execute(command_name, args = {})
      argv = CommandRegistry.build!(command_name, args, vpn_server: @vpn_server)
      command = Shellwords.join(argv)

      Timeout.timeout(@timeout) do
        stdout = +""
        stderr = +""
        exit_code = nil

        Net::SSH.start(@vpn_server.host, @vpn_server.ssh_user, **ssh_options) do |ssh|
          ssh.open_channel do |channel|
            channel.exec(command) do |_ch, success|
              raise "SSH command execution failed" unless success

              channel.on_data { |_inner, data| stdout << data }
              channel.on_extended_data { |_inner, _type, data| stderr << data }
              channel.on_request("exit-status") { |_inner, data| exit_code = data.read_long }
            end
          end

          ssh.loop
        end

        CommandResult.new(successful: exit_code == 0, stdout:, stderr:, exit_code:)
      end
    rescue Timeout::Error => e
      CommandResult.new(successful: false, stdout: "", stderr: "timeout: #{e.class}", exit_code: nil)
    rescue Errno::ECONNREFUSED, Errno::ETIMEDOUT, Errno::EHOSTUNREACH, Errno::ENETUNREACH,
           SocketError, Net::SSH::Exception, KeyError, ArgumentError, RuntimeError => e
      CommandResult.new(successful: false, stdout: "", stderr: "#{e.class}: #{e.message}", exit_code: nil)
    end

    private

    def ssh_options
      options = {
        port: @vpn_server.ssh_port,
        non_interactive: true,
        verify_host_key: verify_host_key_mode,
        use_agent: false,
        keys: []
      }

      if @vpn_server.ssh_private_key.present?
        options[:key_data] = [@vpn_server.ssh_private_key]
        options[:keys_only] = true
        options[:auth_methods] = %w[publickey]
      elsif @vpn_server.ssh_password.present?
        options[:password] = @vpn_server.ssh_password
        options[:auth_methods] = %w[password]
      else
        raise KeyError, "VPN server '#{@vpn_server.name}' has no SSH credentials configured"
      end

      options
    end

    def verify_host_key_mode
      case @vpn_server.ssh_verify_host_key.to_s
      when "always" then :always
      when "accept_new" then :accept_new
      else :never
      end
    end
  end
end
