module Server
  class HealthChecker
    Result = Data.define(:success, :details) do
      def success?
        success
      end
    end

    def self.call(vpn_server:, timeout: Ssh::Client::DEFAULT_TIMEOUT)
      new(vpn_server:, timeout:).call
    end

    def initialize(vpn_server:, timeout: Ssh::Client::DEFAULT_TIMEOUT)
      @vpn_server = vpn_server
      @ssh = Ssh::Client.new(vpn_server:, timeout:)
    end

    def call
      checked_at = Time.current

      unless @ssh.reachable?
        @vpn_server.update!(status: :unreachable)
        ServiceState.record!(
          vpn_server: @vpn_server,
          service_name: :ssh,
          status: :down,
          details: { error: "SSH connection failed" },
          checked_at:
        )
        return Result.new(success: false, details: { error: "SSH connection failed" })
      end

      @vpn_server.update!(status: :active, last_seen_at: checked_at)

      # Try admin script for richer details — optional, doesn't affect active status
      health_result = @ssh.execute(:health)
      details = health_result.success? ? parse_optional_json(health_result.stdout) : { note: "admin script unavailable" }

      ServiceState.record!(
        vpn_server: @vpn_server,
        service_name: :ssh,
        status: :healthy,
        details: details,
        checked_at:
      )
      Result.new(success: true, details:)
    end

    private

    def parse_optional_json(output)
      JSON.parse(output.presence || "{}")
    rescue JSON::ParserError
      output.present? ? { "raw_output" => output.strip } : {}
    end
  end
end
