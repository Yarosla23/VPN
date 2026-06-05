module Server
  class ObservabilityRefresher
    Result = Data.define(:success, :message) do
      def success?
        success
      end
    end

    def self.call(vpn_server:, actor: nil, ip_address: nil)
      new(vpn_server:, actor:, ip_address:).call
    end

    def initialize(vpn_server:, actor:, ip_address:)
      @vpn_server = vpn_server
      @actor = actor
      @ip_address = ip_address
    end

    def call
      health = Server::HealthChecker.call(vpn_server: @vpn_server)
      return failure!("SSH health check failed") unless health.success?

      metrics = Server::MetricsCollector.call(vpn_server: @vpn_server)
      Server::ServiceStateChecker.call(vpn_server: @vpn_server)

      if metrics.success?
        Audit::Recorder.call(
          actor: @actor,
          auditable: @vpn_server,
          action: "server.refresh_observability",
          channel: "web",
          result: "success",
          metadata: { vpn_server_id: @vpn_server.id },
          ip_address: @ip_address
        )
        Result.new(success: true, message: "Server metrics and service states refreshed.")
      else
        failure!(metrics.error || "Metrics collection failed")
      end
    end

    private

    def failure!(message)
      Audit::Recorder.call(
        actor: @actor,
        auditable: @vpn_server,
        action: "server.refresh_observability",
        channel: "web",
        result: "failure",
        metadata: { vpn_server_id: @vpn_server.id, error: message },
        ip_address: @ip_address
      )
      Result.new(success: false, message:)
    end
  end
end
