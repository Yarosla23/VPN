module Vpn
  class ConfigSyncer
    Result = Data.define(:success, :created_count, :updated_count, :message) do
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
      @ssh = Ssh::Client.new(vpn_server:)
    end

    def call
      remote_configs, successful_commands = fetch_remote_configs
      return failure!("Config sync failed") if successful_commands.zero?

      created_count = 0
      updated_count = 0

      remote_configs.each do |remote_config|
        attributes = RemoteConfigPayload.build(remote_payload: remote_config, vpn_server: @vpn_server)
        config = VpnConfig.find_or_initialize_by(uuid: attributes.fetch(:uuid))
        created_count += 1 if config.new_record?
        updated_count += 1 unless config.new_record?

        existing_user = config.user
        config.assign_attributes(attributes.except(:metadata, :vpn_server))
        config.vpn_server = @vpn_server
        config.user ||= existing_user
        config.metadata = (config.metadata || {}).merge(attributes.fetch(:metadata))
        config.save!
      end

      Audit::Recorder.call(
        actor: @actor,
        auditable: @vpn_server,
        action: "vpn.sync_configs",
        channel: "web",
        result: "success",
        metadata: {
          vpn_server_id: @vpn_server.id,
          created_count:,
          updated_count:
        },
        ip_address: @ip_address
      )

      Result.new(
        success: true,
        created_count:,
        updated_count:,
        message: "Sync completed: #{created_count} created, #{updated_count} updated."
      )
    rescue JSON::ParserError, KeyError, ActiveRecord::RecordInvalid => e
      failure!(e.message)
    end

    private

    def extract_remote_configs(output)
      payload = JSON.parse(output)
      case payload
      when Array
        payload
      when Hash
        payload["configs"] || payload["peers"] || []
      else
        []
      end
    end

    def fetch_remote_configs
      successful_commands = 0
      configs = %i[list_peers list_xray_clients].flat_map do |command_name|
        result = @ssh.execute(command_name)
        next [] unless result.success?

        successful_commands += 1
        extract_remote_configs(result.stdout)
      end

      [ configs, successful_commands ]
    end

    def failure!(message)
      Audit::Recorder.call(
        actor: @actor,
        auditable: @vpn_server,
        action: "vpn.sync_configs",
        channel: "web",
        result: "failure",
        metadata: { vpn_server_id: @vpn_server.id, error: message },
        ip_address: @ip_address
      )
      Result.new(success: false, created_count: 0, updated_count: 0, message:)
    end
  end
end
