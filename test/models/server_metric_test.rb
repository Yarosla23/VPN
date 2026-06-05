require "test_helper"

class ServerMetricTest < ActiveSupport::TestCase
  test "fixture is valid" do
    assert server_metrics(:recent).valid?
  end

  test "requires collected_at" do
    metric = server_metrics(:recent).dup
    metric.collected_at = nil

    assert_not metric.valid?
    assert_includes metric.errors[:collected_at], "can't be blank"
  end
end
