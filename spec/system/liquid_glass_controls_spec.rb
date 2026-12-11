require "rails_helper"
require "capybara/rspec"
require "warden/test/helpers"

RSpec.describe "Liquid Glass controls", type: :system do
  include Warden::Test::Helpers

  let(:user) { User.create!(email: "glass-controls@example.com", password: "password123", auto_time_zone: false) }
  let(:workspace) { Workspace.create!(name: "Editorial", slug: "glass-controls") }

  before do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ] do |options|
      options.add_argument("--disable-webgl")
    end
    Membership.create!(user:, workspace:, role: :owner)
    login_as user, scope: :user
  end

  after { Warden.test_reset! }

  it "keeps calendar and Library view selectors keyboard-operable on a narrow screen" do
    visit kalendarium_path(workspace_slug: workspace.slug, view: "month", date: "2026-06-02")
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 320, height: 844,
      deviceScaleFactor: 1, mobile: true)
    expect(page).to have_css(".notae-shell.is-mobile-viewport")

    calendar_view = find('nav.notae-glass-segments[aria-label="Calendar view"]')
    expect(calendar_view).to have_css('a[aria-current="page"]', text: "Month")
    expect(calendar_view.evaluate_script("this.getBoundingClientRect().right")).to be <= 320
    expect(find('nav.notae-glass-button-group[aria-label="Calendar period"]').evaluate_script(
      "this.getBoundingClientRect().right"
    )).to be <= 320
    calendar_view.find_link("Week").send_keys(:enter)
    expect(page).to have_css('nav[aria-label="Calendar view"] a[aria-current="page"]', text: "Week")

    visit workspace_library_path(workspace_slug: workspace.slug, view_mode: "list")
    within('nav.notae-glass-segments[aria-label="Library view"]') do
      expect(page).to have_css('a[aria-current="true"]', text: "List")
      find_link("Thumbnails").send_keys(:enter)
      expect(page).to have_css('a[aria-current="true"]', text: "Thumbnails")
    end
  end

  it "saves a labelled settings switch and confirms the change with a status message" do
    visit workspace_preferences_path(workspace_slug: workspace.slug)
    toggle = find_field("Reduce Notae AI loader motion", visible: :all)
    expect(toggle[:role]).to eq("switch")

    find('[aria-label="Save glass intensity"]').send_keys(:tab)
    expect(toggle.evaluate_script("this === document.activeElement")).to be(true)
    toggle.send_keys(:space)
    expect(page).to have_css('#settings_flash_messages [role="status"]', text: "Preferences updated.")
    expect(user.reload.reduce_ai_loader_motion).to be(true)
  end

  it "opens the Templates dropdown without animation or blur when requested by the device" do
    nota = workspace.pages.create!(title: "Untitled", created_by: user)
    visit page_path(workspace_slug: workspace.slug, id: nota)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [
      { name: "prefers-reduced-motion", value: "reduce" },
      { name: "prefers-reduced-transparency", value: "reduce" }
    ])

    find(".notae-topbar-templates > summary").send_keys(:enter)
    panel = find(".notae-topbar-templates[open] > .notae-db-inline-panel")
    expect(panel).to have_button("Debug Tech Checklist")
    expect(panel.evaluate_script("getComputedStyle(this).animationName")).to eq("none")
    expect(panel.evaluate_script("getComputedStyle(this).backdropFilter")).to eq("none")
  end
end
