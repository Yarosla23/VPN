module Audit
  class Recorder
    def self.call(...)
      new(...).call
    end

    def initialize(actor:, action:, auditable: nil, channel: "web", result: "success", metadata: {}, ip_address: nil,
                   occurred_at: Time.current)
      @actor = actor
      @action = action
      @auditable = auditable
      @channel = channel
      @result = result
      @metadata = metadata
      @ip_address = ip_address
      @occurred_at = occurred_at
    end

    def call
      AuditLog.create!(
        user: @actor,
        auditable: @auditable,
        action: @action,
        channel: @channel,
        result: @result,
        metadata: @metadata.deep_stringify_keys,
        ip_address: @ip_address,
        occurred_at: @occurred_at
      )
    rescue StandardError => e
      Rails.logger.error("Audit::Recorder failed: #{e.class}: #{e.message}")
      nil
    end
  end
end
