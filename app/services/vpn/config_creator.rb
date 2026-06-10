module Vpn
  class ConfigCreator
    Result = Data.define(:success, :vpn_config, :message) do
      def success?
        success
      end
    end

    def self.call(vpn_server:, attributes:, actor:, ip_address: nil)
      new(vpn_server:, attributes:, actor:, ip_address:).call
    end

    def initialize(vpn_server:, attributes:, actor:, ip_address:)
      @vpn_server = vpn_server
      @attributes = attributes
      @actor = actor
      @ip_address = ip_address
      @ssh = Ssh::Client.new(vpn_server:)
    end

    def call
      vpn_config = @vpn_server.vpn_configs.new(
        uuid: SecureRandom.uuid,
        name: @attributes.fetch(:name),
        vpn_type: @attributes.fetch(:vpn_type, @vpn_server.vpn_type),
        user: @attributes[:user],
        assigned_to_label: remote_label,
        status: :draft
      )

      unless vpn_config.valid?
        return Result.new(success: false, vpn_config:, message: "Validation failed.")
      end

      result = @ssh.execute(create_command, uuid: vpn_config.uuid, label: remote_label)
      unless result.success?
        vpn_config.errors.add(:base, result.stderr.presence || "Remote create_peer failed")
        audit_failure(vpn_config, result.stderr.presence || "Remote create_peer failed")
        return Result.new(success: false, vpn_config:, message: "Remote create failed.")
      end

      remote_payload = extract_remote_payload(result.stdout)
      attributes = RemoteConfigPayload.build(remote_payload:, vpn_server: @vpn_server)
      attributes[:vpn_type] = vpn_type
      vpn_config.assign_attributes(attributes.except(:metadata, :vpn_server))
      vpn_config.metadata = attributes.fetch(:metadata)
      vpn_config.save!

      Audit::Recorder.call(
        actor: @actor,
        auditable: vpn_config,
        action: "vpn.create_config",
        channel: "web",
        result: "success",
        metadata: { vpn_server_id: @vpn_server.id, uuid: vpn_config.uuid },
        ip_address: @ip_address
      )

      Result.new(success: true, vpn_config:, message: "VPN config created on the server.")
    rescue JSON::ParserError, KeyError, ActiveRecord::RecordInvalid => e
      vpn_config ||= @vpn_server.vpn_configs.new(@attributes)
      vpn_config.errors.add(:base, e.message)
      audit_failure(vpn_config, e.message)
      Result.new(success: false, vpn_config:, message: e.message)
    end

    private

    def remote_label
      @remote_label ||= begin
        candidate = @attributes[:assigned_to_label].presence || @attributes.fetch(:name)
        sanitized = ActiveSupport::Inflector.transliterate(candidate.to_s)
          .downcase
          .gsub(/[^a-z0-9._-]+/, "-")
          .gsub(/\A-+|-+\z/, "")
          .first(64)

        sanitized.presence || "config-#{SecureRandom.hex(4)}"
      end
    end

    def extract_remote_payload(output)
      payload = JSON.parse(output)
      return payload if payload.is_a?(Hash) && payload["uuid"].present?
      return payload.fetch("config") if payload.is_a?(Hash) && payload["config"].is_a?(Hash)

      raise KeyError, "Remote payload must include config data"
    end

    def create_command
      vpn_type == "xray" ? :create_xray_client : :create_peer
    end

    def vpn_type
      @attributes.fetch(:vpn_type, @vpn_server.vpn_type).to_s
    end

    def audit_failure(vpn_config, message)
      Audit::Recorder.call(
        actor: @actor,
        auditable: vpn_config.persisted? ? vpn_config : nil,
        action: "vpn.create_config",
        channel: "web",
        result: "failure",
        metadata: { vpn_server_id: @vpn_server.id, error: message },
        ip_address: @ip_address
      )
    end
  end
end
