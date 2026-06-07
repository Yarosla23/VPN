require "test_helper"

module Vpn
  class AllowedIpsBuilderTest < ActiveSupport::TestCase
    test "returns full tunnel when no cidrs are excluded" do
      assert_equal [ "0.0.0.0/0", "::/0" ], AllowedIpsBuilder.call(excluded_cidrs: [])
    end

    test "excludes ipv4 cidr from full tunnel" do
      allowed_ips = AllowedIpsBuilder.call(excluded_cidrs: [ "0.0.0.0/1" ])

      assert_equal [ "128.0.0.0/1", "::/0" ], allowed_ips
    end

    test "excludes ipv6 cidr from full tunnel" do
      allowed_ips = AllowedIpsBuilder.call(excluded_cidrs: [ "::/1" ])

      assert_equal [ "0.0.0.0/0", "8000::/1" ], allowed_ips
    end

    test "merges overlapping excluded cidrs" do
      allowed_ips = AllowedIpsBuilder.call(excluded_cidrs: [ "10.0.0.0/8", "10.1.0.0/16" ])

      assert_not_includes allowed_ips, "10.0.0.0/8"
      assert_includes allowed_ips, "::/0"
    end
  end
end
