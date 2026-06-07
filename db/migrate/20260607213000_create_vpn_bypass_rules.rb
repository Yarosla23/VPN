class CreateVpnBypassRules < ActiveRecord::Migration[7.2]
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

  def change
    create_table :vpn_bypass_rules do |t|
      t.string :name, null: false
      t.text :description
      t.jsonb :domains, null: false, default: []
      t.jsonb :cidrs, null: false, default: []
      t.boolean :enabled, null: false, default: true
      t.integer :position, null: false, default: 0

      t.timestamps
    end

    add_index :vpn_bypass_rules, :enabled
    add_index :vpn_bypass_rules, :position

    reversible do |dir|
      dir.up { seed_default_rules }
    end
  end

  private

  def seed_default_rules
    now = Time.current
    DEFAULT_RULES.each_with_index do |rule, index|
      execute <<~SQL.squish
        INSERT INTO vpn_bypass_rules
          (name, description, domains, cidrs, enabled, position, created_at, updated_at)
        VALUES
          (
            #{quote(rule.fetch(:name))},
            #{quote(rule.fetch(:description))},
            #{quote(rule.fetch(:domains).to_json)}::jsonb,
            '[]'::jsonb,
            TRUE,
            #{index + 1},
            #{quote(now)},
            #{quote(now)}
          )
      SQL
    end
  end
end
