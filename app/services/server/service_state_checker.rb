module Server
  class ServiceStateChecker
    SERVICE_COMMANDS = {
      amneziawg: :awg_status,
      bbr: :bbr_status,
      xray: :xray_status
    }.freeze

    def self.call(vpn_server:)
      new(vpn_server:).call
    end

    def initialize(vpn_server:)
      @vpn_server = vpn_server
      @ssh = Ssh::Client.new(vpn_server:)
    end

    def call
      checked_at = Time.current

      SERVICE_COMMANDS.each_with_object({}) do |(service_name, command_name), statuses|
        result = @ssh.execute(command_name)
        if result.success?
          payload = parse_payload(result.stdout)
          status_value = normalize_status(payload["status"])
          ServiceState.record!(
            vpn_server: @vpn_server,
            service_name:,
            status: status_value,
            details: payload,
            checked_at:
          )
          statuses[service_name] = status_value
        else
          ServiceState.record!(
            vpn_server: @vpn_server,
            service_name:,
            status: :down,
            details: { error: result.stderr },
            checked_at:
          )
          statuses[service_name] = :down
        end
      end
    end

    private

    def parse_payload(output)
      JSON.parse(output.presence || "{}")
    rescue JSON::ParserError
      { "raw_output" => output.to_s.strip }
    end

    def normalize_status(raw_status)
      case raw_status.to_s
      when "ok", "healthy", "active", "enabled", "running"
        :healthy
      when "degraded", "warning"
        :degraded
      when "down", "failed", "disabled", "inactive", "stopped"
        :down
      else
        :unknown
      end
    end
  end
end
