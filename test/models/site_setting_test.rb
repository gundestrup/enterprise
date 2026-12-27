require "test_helper"

class SiteSettingTest < ActiveSupport::TestCase
  setup { SiteSetting.delete_all }

  test ".instance returns singleton record" do
    setting = SiteSetting.instance
    assert setting.persisted?
    assert_equal setting.id, SiteSetting.instance.id
  end

  test ".instance defaults allow_signups to true" do
    setting = SiteSetting.instance
    assert setting.allow_signups
  end

  test ".allow_signups? delegates to the singleton record" do
    SiteSetting.instance.update!(allow_signups: false)
    refute SiteSetting.allow_signups?
  end
end
