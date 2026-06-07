require "ipaddr"

class VpnBypassRule < ApplicationRecord
  DOMAIN_PATTERN = /\A(\*\.)?[a-z0-9][a-z0-9.-]*[a-z0-9]\z/i
  DEFAULT_RULES = [
    {
      name: "Ozon",
      description: "Маркетплейс Ozon и связанные домены.",
      domains: [ "ozon.ru", "*.ozon.ru", "ozonusercontent.com", "*.ozonusercontent.com", "ozonstatic.ru", "*.ozonstatic.ru" ]
    },
    {
      name: "VK",
      description: "VK, медиа и пользовательский контент VK.",
      domains: [ "vk.com", "*.vk.com", "vk.ru", "*.vk.ru", "userapi.com", "*.userapi.com", "vkuseraudio.net", "*.vkuseraudio.net", "vk-cdn.net", "*.vk-cdn.net", "vkvideo.ru", "*.vkvideo.ru" ]
    },
    {
      name: "Wildberries",
      description: "Wildberries, WB и CDN-корзины.",
      domains: [ "wildberries.ru", "*.wildberries.ru", "wb.ru", "*.wb.ru", "wbbasket.ru", "*.wbbasket.ru" ]
    },
    {
      name: "Госуслуги",
      description: "ЕПГУ и ЕСИА.",
      domains: [ "gosuslugi.ru", "*.gosuslugi.ru", "esia.gosuslugi.ru" ]
    },
    {
      name: "Яндекс Музыка",
      description: "Музыка и медиастатика Яндекса.",
      domains: [ "music.yandex.ru", "yastatic.net", "*.yastatic.net", "yandex.net", "*.yandex.net" ]
    },
    {
      name: "Яндекс Карты и Погода",
      description: "Карты, навигация, погода и статические ресурсы Яндекса.",
      domains: [ "maps.yandex.ru", "yandex.ru", "weather.yandex.ru", "yandex.com", "yastatic.net", "*.yastatic.net", "yandex.net", "*.yandex.net" ]
    }
  ].freeze

  scope :enabled, -> { where(enabled: true) }
  scope :ordered, -> { order(:position, :name) }

  has_many :vpn_bypass_rule_assignments, dependent: :delete_all
  has_many :vpn_servers, through: :vpn_bypass_rule_assignments

  before_validation :normalize_domains
  before_validation :normalize_cidrs

  validates :name, presence: true, length: { maximum: 120 }
  validates :description, length: { maximum: 500 }, allow_blank: true
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :domains_are_valid
  validate :cidrs_are_valid

  def self.enabled_cidrs
    enabled.ordered.pluck(:cidrs).flatten.compact_blank
  end

  def self.seed_defaults!
    DEFAULT_RULES.each_with_index do |attributes, index|
      rule = find_or_initialize_by(name: attributes.fetch(:name))
      rule.assign_attributes(attributes.merge(position: index + 1, enabled: true))
      rule.save!
    end
  end

  def domains_text
    domains.join("\n")
  end

  def domains_text=(value)
    self.domains = normalize_lines(value)
  end

  def cidrs_text
    cidrs.join("\n")
  end

  def cidrs_text=(value)
    self.cidrs = normalize_lines(value)
  end

  private

  def normalize_domains
    self.domains = normalize_lines(domains).map(&:downcase).uniq
  end

  def normalize_cidrs
    self.cidrs = normalize_lines(cidrs).uniq
  end

  def normalize_lines(value)
    Array(value).flat_map { |line| line.to_s.split(/[\r\n,]/) }
      .map { |line| line.gsub(/\s+#.*\z/, "").strip }
      .compact_blank
  end

  def domains_are_valid
    domains.each do |domain|
      next if domain.match?(DOMAIN_PATTERN)

      errors.add(:domains, "contains invalid domain: #{domain}")
    end
  end

  def cidrs_are_valid
    cidrs.each do |cidr|
      IPAddr.new(cidr)
    rescue IPAddr::InvalidAddressError
      errors.add(:cidrs, "contains invalid CIDR: #{cidr}")
    end
  end
end
