module Vpn
  class RemoteConfigPayload
    KNOWN_KEYS = %w[
      uuid name label public_key allowed_ips endpoint status activated_at disabled_at revoked_at
    ].freeze

    def self.build(remote_payload:, vpn_server:)
      payload = remote_payload.deep_stringify_keys
      uuid = payload.fetch("uuid")

      {
        uuid:,
        vpn_server:,
        name: payload["name"].presence || payload["label"].presence || "Config #{uuid.first(8)}",
        assigned_to_label: payload["label"].presence,
        public_key: payload["public_key"].presence,
        allowed_ips: payload["allowed_ips"].presence,
        endpoint: payload["endpoint"].presence || default_endpoint(vpn_server, payload),
        status: normalize_status(payload["status"]),
        activated_at: parse_time(payload["activated_at"]),
        disabled_at: parse_time(payload["disabled_at"]),
        revoked_at: parse_time(payload["revoked_at"]),
        metadata: payload.except(*KNOWN_KEYS).merge("last_server_sync_at" => Time.current.iso8601)
      }
    end

    def self.default_endpoint(vpn_server, payload)
      port = payload["port"].presence || 51820
      "#{vpn_server.host}:#{port}"
    end

    def self.normalize_status(raw_status)
      case raw_status.to_s
      when "active", "enabled", "running"
        :active
      when "disabled", "inactive"
        :disabled
      when "revoked"
        :revoked
      when "rotating"
        :rotating
      when "failed", "error"
        :failed
      else
        :draft
      end
    end

    def self.parse_time(value)
      return if value.blank?

      Time.zone.parse(value.to_s)
    rescue ArgumentError
      nil
    end
  end
end
