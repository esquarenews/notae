require "rails_helper"
require "capybara/rspec"
require "warden/test/helpers"

RSpec.describe "Glass appearance", type: :system do
  include Warden::Test::Helpers

  after { Warden.test_reset! }

  it "previews a keyboard adjustment and applies the saved intensity to the workspace" do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ]
    user = User.create!(email: "glass-appearance@example.com", password: "password123", auto_time_zone: false)
    workspace = Workspace.create!(name: "Studio", slug: "appearance-studio")
    Membership.create!(workspace:, user:, role: :owner)
    login_as user, scope: :user

    visit workspace_preferences_path(workspace_slug: workspace.slug)
    expect(page).to have_css(".notae-shell:not(.is-layout-hydrating)")
    slider = find_field("Glass intensity")
    default_filter = find(".notae-topbar").evaluate_script("getComputedStyle(this).backdropFilter")
    expect(default_filter).to include("blur(13.2px)")

    slider.send_keys(:home)
    expect(page).to have_css('input[type="range"][aria-valuetext="0%"]')
    expect(find(".notae-topbar").evaluate_script("getComputedStyle(this).backdropFilter")).to include("blur(0px)")
    expect(user.reload.glass_intensity).to eq(55)

    within(".notae-glass-preference") { click_button "Save" }
    expect(page).to have_text("Preferences updated.")
    expect(page).to have_field("Glass intensity", with: "0")
    expect(user.reload.glass_intensity).to eq(0)

    find_field("Glass intensity").send_keys(:end)
    expect(page).to have_css('input[type="range"][aria-valuetext="100%"]')
    find(".notae-topbar-actions").click_link "Close"
    expect(page).to have_css('body[style="--notae-glass-intensity: 0"]')
    expect(find(".notae-topbar").evaluate_script("getComputedStyle(this).backdropFilter")).to include("blur(0px)")
  end
end
