module Server
  class MetricsCollector
    Result = Data.define(:success, :metric, :error) do
      def success?
        success
      end
    end

    def self.call(vpn_server:)
      new(vpn_server:).call
    end

    def initialize(vpn_server:)
      @vpn_server = vpn_server
      @ssh = Ssh::Client.new(vpn_server:)
    end

    def call
      result = @ssh.execute(:metrics)
      checked_at = Time.current

      unless result.success?
        ServiceState.record!(
          vpn_server: @vpn_server,
          service_name: :ssh,
          status: :down,
          details: { error: result.stderr },
          checked_at:
        )
        return Result.new(success: false, metric: nil, error: result.stderr)
      end

      payload = JSON.parse(result.stdout)
      metric = ServerMetric.create!(
        vpn_server: @vpn_server,
        cpu_usage: payload.fetch("cpu_usage"),
        ram_used_mb: payload.fetch("ram_used_mb"),
        ram_total_mb: payload.fetch("ram_total_mb"),
        disk_used_mb: payload.fetch("disk_used_mb"),
        disk_total_mb: payload.fetch("disk_total_mb"),
        network_rx_bytes: payload.fetch("network_rx_bytes"),
        network_tx_bytes: payload.fetch("network_tx_bytes"),
        load_average: payload.fetch("load_average"),
        raw: payload,
        collected_at: checked_at
      )

      @vpn_server.update!(status: :active, last_seen_at: checked_at)
      ServiceState.record!(
        vpn_server: @vpn_server,
        service_name: :ssh,
        status: :healthy,
        details: { source: "metrics" },
        checked_at:
      )
      Result.new(success: true, metric:, error: nil)
    rescue JSON::ParserError, KeyError => e
      Audit::Recorder.call(
        actor: nil,
        action: "server.metrics.parse_failed",
        channel: "job",
        result: "failure",
        metadata: { vpn_server_id: @vpn_server.id, error: e.class.name }
      )
      Result.new(success: false, metric: nil, error: e.message)
    end
  end
end
