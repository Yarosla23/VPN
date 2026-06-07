admin_email = ENV.fetch("ADMIN_EMAIL", "admin@andvpn.local")
admin_password = ENV.fetch("ADMIN_PASSWORD", "ChangeMe123!")

admin = User.find_or_initialize_by(email: admin_email)
admin.assign_attributes(
  name: ENV.fetch("ADMIN_NAME", "AndVPN Admin"),
  role: :admin,
  active: true
)
admin.password = admin_password if admin.new_record?
admin.save!

VpnBypassRule.seed_defaults!

puts "Admin user ready: #{admin.email}"
puts "VPN bypass rules ready: #{VpnBypassRule.count}"
puts "Add VPN servers via the admin UI at /admin/vpn_servers/new"
