class AuditLog < ApplicationRecord
  enum :result, {
    success: "success",
    failure: "failure",
    denied: "denied"
  }, default: :success

  enum :channel, {
    web: "web",
    telegram: "telegram",
    job: "job"
  }, default: :web

  belongs_to :user, optional: true
  belongs_to :auditable, polymorphic: true, optional: true

  validates :action, :occurred_at, presence: true
end
