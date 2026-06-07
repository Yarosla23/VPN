require "ipaddr"
require "socket"

module Vpn
  class AllowedIpsBuilder
    IPV4_BITS = 32
    IPV6_BITS = 128
    IPV4_FAMILY = Socket::AF_INET
    IPV6_FAMILY = Socket::AF_INET6
    FULL_TUNNEL = [ "0.0.0.0/0", "::/0" ].freeze

    def self.call(excluded_cidrs:)
      new(excluded_cidrs:).call
    end

    def initialize(excluded_cidrs:)
      @excluded_networks = Array(excluded_cidrs).compact_blank.map { |cidr| IPAddr.new(cidr) }
    end

    def call
      return FULL_TUNNEL if @excluded_networks.empty?

      allowed_for(IPV4_BITS, IPV4_FAMILY) + allowed_for(IPV6_BITS, IPV6_FAMILY)
    end

    private

    def allowed_for(bit_size, family)
      exclusions = merged_ranges(networks_for(family))
      ranges = complement_ranges(exclusions, max_address(bit_size))

      ranges.flat_map { |range| range_to_cidrs(range.first, range.last, bit_size, family) }
    end

    def networks_for(family)
      @excluded_networks.select do |network|
        family == IPV4_FAMILY ? network.ipv4? : network.ipv6?
      end
    end

    def merged_ranges(networks)
      networks.map { |network| network.to_range.first.to_i..network.to_range.last.to_i }
        .sort_by(&:first)
        .each_with_object([]) do |range, ranges|
          if ranges.empty? || range.first > ranges.last.last + 1
            ranges << range
          else
            ranges[-1] = ranges.last.first..[ ranges.last.last, range.last ].max
          end
        end
    end

    def complement_ranges(exclusions, max_address)
      cursor = 0
      exclusions.each_with_object([]) do |range, ranges|
        ranges << (cursor..range.first - 1) if cursor < range.first
        cursor = [ cursor, range.last + 1 ].max
      end.tap do |ranges|
        ranges << (cursor..max_address) if cursor <= max_address
      end
    end

    def range_to_cidrs(first_address, last_address, bit_size, family)
      cidrs = []
      cursor = first_address

      while cursor <= last_address
        block_size = largest_block_size(cursor, last_address, bit_size)
        prefix = bit_size - Math.log2(block_size).to_i
        cidrs << "#{IPAddr.new(cursor, family).mask(prefix)}/#{prefix}"
        cursor += block_size
      end

      cidrs
    end

    def largest_block_size(first_address, last_address, bit_size)
      remaining_size = highest_power_of_two(last_address - first_address + 1)
      aligned_size = first_address.zero? ? 2**bit_size : first_address & -first_address

      [ aligned_size, remaining_size ].min
    end

    def highest_power_of_two(value)
      2**Math.log2(value).floor
    end

    def max_address(bit_size)
      2**bit_size - 1
    end
  end
end
