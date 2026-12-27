class SiteSetting < ApplicationRecord
  validates :allow_signups, inclusion: { in: [ true, false ] }

  class << self
    def instance
      first_or_create!(allow_signups: true)
    end

    def allow_signups?
      instance.allow_signups?
    end
  end
end
