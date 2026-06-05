module ApplicationHelper
  SPARKLINE_WIDTH = 180
  SPARKLINE_HEIGHT = 48

  def app_nav_link_to(label, path, active: false)
    base_classes = "inline-flex items-center rounded-full px-4 py-2 text-sm font-medium transition"
    state_classes =
      if active
        "bg-zinc-900 text-white shadow-sm"
      else
        "text-zinc-600 hover:bg-white hover:text-zinc-950"
      end

    link_to label, path, class: "#{base_classes} #{state_classes}"
  end

  def admin_nav_link_to(label, path, active: false)
    base_classes = "flex items-center gap-3 rounded-xl px-4 py-3 text-sm font-medium transition"
    state_classes =
      if active
        "bg-zinc-900 text-white shadow-sm"
      else
        "text-zinc-600 hover:bg-zinc-100 hover:text-zinc-950"
      end

    link_to label, path, class: "#{base_classes} #{state_classes}"
  end

  def role_badge_classes(role)
    case role.to_s
    when "admin"
      "bg-emerald-100 text-emerald-800"
    when "operator"
      "bg-sky-100 text-sky-800"
    else
      "bg-zinc-200 text-zinc-700"
    end
  end

  def state_badge_classes(state)
    case state.to_s
    when "active", "healthy", "processed", "success"
      "bg-emerald-100 text-emerald-800"
    when "draft", "received", "unknown"
      "bg-amber-100 text-amber-800"
    when "degraded", "rotating"
      "bg-orange-100 text-orange-800"
    when "disabled", "revoked", "down", "failed", "failure", "rejected", "denied", "unreachable"
      "bg-red-100 text-red-800"
    else
      "bg-zinc-200 text-zinc-700"
    end
  end

  def state_label(state)
    t("states.#{state}", default: state.to_s.humanize)
  end

  def role_label(role)
    t("roles.#{role}", default: role.to_s.humanize)
  end

  def channel_label(channel)
    t("channels.#{channel}", default: channel.to_s.humanize)
  end

  def ssh_auth_method_label(vpn_server, no_credentials: false)
    key = if no_credentials
            :not_set
          elsif vpn_server.ssh_auth_method == :key
            :key
          else
            :password
          end

    t("ssh.auth_methods.#{key}")
  end

  def host_key_verification_label(value)
    t("ssh.host_key.#{value}", default: value.to_s.humanize)
  end

  def audit_target_label(audit_log)
    return t("common.system") if audit_log.auditable.blank?

    "#{audit_log.auditable_type} ##{audit_log.auditable_id}"
  end

  def bytes_to_human(bytes)
    value = bytes.to_i.to_f
    units = %w[B KB MB GB TB]
    unit = units.shift

    while value >= 1024 && units.any?
      value /= 1024.0
      unit = units.shift
    end

    "#{format('%.1f', value)} #{unit}"
  end

  def metric_percent(used, total)
    return 0 if total.to_i <= 0

    ((used.to_f / total.to_f) * 100).round(1)
  end

  def sparkline_points(values, width: SPARKLINE_WIDTH, height: SPARKLINE_HEIGHT)
    numeric_values = values.compact.map(&:to_f)
    return "" if numeric_values.empty?

    min = numeric_values.min
    max = numeric_values.max
    range = max - min
    step = numeric_values.size > 1 ? width.to_f / (numeric_values.size - 1) : width.to_f

    numeric_values.each_with_index.map do |value, index|
      x = (index * step).round(2)
      normalized = range.zero? ? 0.5 : (value - min) / range
      y = (height - (normalized * height)).round(2)
      "#{x},#{y}"
    end.join(" ")
  end

  def sparkline_svg(values, stroke: "rgb(15 23 42)")
    points = sparkline_points(values)
    return "".html_safe if points.blank?

    tag.svg(viewBox: "0 0 #{SPARKLINE_WIDTH} #{SPARKLINE_HEIGHT}", class: "h-12 w-full") do
      tag.polyline(
        fill: "none",
        stroke:,
        "stroke-width": 3,
        points:
      )
    end
  end
end
