class VpnConfig < ApplicationRecord
  enum :vpn_type, { amneziawg: "amneziawg", xray: "xray" }, default: :amneziawg

  enum :status, {
    draft: "draft",
    active: "active",
    disabled: "disabled",
    revoked: "revoked",
    rotating: "rotating",
    failed: "failed"
  }, default: :draft

  belongs_to :vpn_server
  belongs_to :user, optional: true

  has_many :audit_logs, as: :auditable, dependent: :nullify

  before_validation :ensure_uuid

  validates :name, presence: true
  validates :vpn_type, presence: true
  validates :allowed_ips, :endpoint, presence: true, unless: :pending_remote_provisioning?
  validates :name, length: { maximum: 120 }
  validates :uuid, presence: true, uniqueness: true

  AWG_INTERFACE_PARAMS = %w[Jc Jmin Jmax S1 S2 S3 S4 H1 H2 H3 H4].freeze

  def has_client_key?
    return xray_client_ready? if xray?

    metadata["private_key"].present?
  end

  def config_file_content
    return nil unless has_client_key?
    return xray_config_file_content if xray?

    m = metadata
    lines = []
    lines << "[Interface]"
    lines << "PrivateKey = #{m["private_key"]}"
    lines << "Address = #{allowed_ips&.gsub("/32", "/24")}"
    lines << "DNS = 1.1.1.1, 8.8.8.8"

    AWG_INTERFACE_PARAMS.each do |param|
      val = m[param.downcase] || m[param]
      lines << "#{param} = #{val}" if val.present?
    end

    lines << ""
    lines << "[Peer]"
    lines << "PublicKey = #{m["server_public_key"]}"  if m["server_public_key"].present?
    lines << "PresharedKey = #{m["preshared_key"]}"   if m["preshared_key"].present?
    lines << "AllowedIPs = #{client_allowed_ips.join(", ")}"
    lines << "Endpoint = #{endpoint}"
    lines << "PersistentKeepalive = 25"

    lines.join("\n")
  end

  def client_allowed_ips
    Vpn::AllowedIpsBuilder.call(excluded_cidrs: vpn_server.vpn_bypass_cidrs)
  end

  def qr_svg
    content = config_file_content
    return nil unless content

    RQRCode::QRCode.new(content, level: :m).as_svg(
      offset: 0,
      color: "000000",
      shape_rendering: "crispEdges",
      module_size: 5,
      standalone: true,
      use_path: true,
      viewbox: true
    )
  end

  def config_filename
    base = name.to_s.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-+|-+\z/, "")
    extension = xray? ? "json" : "conf"

    "#{base.presence || uuid.first(8)}.#{extension}"
  end

  private

  def ensure_uuid
    self.uuid ||= SecureRandom.uuid
  end

  def pending_remote_provisioning?
    draft? && (allowed_ips.blank? || endpoint.blank?)
  end

  def xray_config_file_content
    Vpn::XrayClientConfigBuilder.call(vpn_config: self)
  end

  def xray_client_ready?
    endpoint.present? && metadata["client_id"].present? && metadata["reality_public_key"].present?
  end
end
