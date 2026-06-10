module Vpn
  class XrayClientConfigBuilder
    SOCKS_PORT = 10_808

    def self.call(vpn_config:)
      new(vpn_config:).call
    end

    def initialize(vpn_config:)
      @vpn_config = vpn_config
      @metadata = vpn_config.metadata
    end

    def call
      JSON.pretty_generate(
        log: { loglevel: "warning" },
        inbounds:,
        outbounds:,
        routing:
      )
    end

    private

    attr_reader :vpn_config, :metadata

    def inbounds
      [
        {
          tag: "socks-in",
          listen: "127.0.0.1",
          port: SOCKS_PORT,
          protocol: "socks",
          settings: { udp: true }
        }
      ]
    end

    def outbounds
      [
        proxy_outbound,
        { tag: "direct", protocol: "freedom" },
        { tag: "block", protocol: "blackhole" }
      ]
    end

    def proxy_outbound
      host, port = vpn_config.endpoint.to_s.split(":", 2)

      {
        tag: "proxy",
        protocol: "vless",
        settings: {
          vnext: [
            {
              address: host,
              port: port.to_i,
              users: [
                {
                  id: metadata.fetch("client_id", vpn_config.uuid),
                  encryption: "none",
                  flow: metadata.fetch("flow", "xtls-rprx-vision")
                }
              ]
            }
          ]
        },
        streamSettings: {
          network: "tcp",
          security: "reality",
          realitySettings: {
            serverName: metadata.fetch("server_name", "www.microsoft.com"),
            fingerprint: "chrome",
            publicKey: metadata.fetch("reality_public_key"),
            shortId: metadata.fetch("short_id"),
            spiderX: "/"
          }
        }
      }
    end

    def routing
      {
        domainStrategy: "IPIfNonMatch",
        rules: routing_rules
      }
    end

    def routing_rules
      rules = []
      domains = xray_domains(vpn_config.vpn_server.vpn_bypass_domains)
      cidrs = vpn_config.vpn_server.vpn_bypass_cidrs

      rules << { type: "field", domain: domains, outboundTag: "direct" } if domains.any?
      rules << { type: "field", ip: cidrs, outboundTag: "direct" } if cidrs.any?
      rules
    end

    def xray_domains(domains)
      domains.map do |domain|
        normalized = domain.to_s.delete_prefix("*.").strip.downcase
        "domain:#{normalized}" if normalized.present?
      end.compact.uniq
    end
  end
end
