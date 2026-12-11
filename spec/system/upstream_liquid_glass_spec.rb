require "rails_helper"
require "capybara/rspec"
require "warden/test/helpers"

RSpec.describe "Upstream Liquid Glass components", type: :system do
  include Warden::Test::Helpers

  let(:user) { User.create!(email: "upstream-glass@example.com", password: "password123", auto_time_zone: false) }
  let(:workspace) { Workspace.create!(name: "Editorial", slug: "upstream-glass") }

  before do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ] do |options|
      options.add_argument("--enable-unsafe-swiftshader")
    end
    Membership.create!(user:, workspace:, role: :owner)
    login_as user, scope: :user
  end

  after { Warden.test_reset! }

  it "renders the WebGL toolbar and connects the slider and switch to Rails preferences" do
    visit workspace_preferences_path(workspace_slug: workspace.slug)
    expect(page).to have_css(".notae-topbar[data-glass-ready] > canvas", wait: 15)
    expect(page).to have_css('[data-notae-glass-active="range"] canvas', wait: 12)

    toggle = find('.notae-upstream-switch [role="switch"][aria-checked="false"]', match: :first)
    toggle.send_keys(:space)
    expect(page).to have_css('#settings_flash_messages [role="status"]', text: "Preferences updated.", visible: :all, wait: 8)
    expect(user.reload.reduce_ai_loader_motion).to be(true)

    slider = find('.notae-upstream-range input[type="range"]', visible: :all)
    slider.send_keys(:end)
    expect(page).to have_css(".notae-glass-preference output", text: "100%")
    expect(user.reload.glass_intensity).to eq(55)
    within(".notae-glass-preference") { click_button "Save" }
    expect(page).to have_css('body[style^="--notae-glass-intensity: 100"]')
    expect(user.reload.glass_intensity).to eq(100)

    expect(page).to have_css('[data-notae-glass-active="range"] canvas', wait: 12)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [
      { name: "prefers-reduced-transparency", value: "reduce" }
    ])
    expect(page).to have_field("Glass intensity", with: "100")
    expect(page).to have_no_css(".notae-topbar[data-glass-ready]")
  end

  it "uses the upstream tabs and date buttons at phone width" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 320, height: 844,
      deviceScaleFactor: 1, mobile: true)
    visit kalendarium_path(workspace_slug: workspace.slug, view: "month", date: "2026-06-02")

    tabs = find('[data-notae-glass-active="segments"] [role="radiogroup"]', wait: 10)
    expect(tabs).to have_css('[role="radio"][aria-checked="true"]', text: "Month")
    date_group = find('[data-notae-glass-active="button-group"] [role="toolbar"]')
    expect(date_group.evaluate_script("this.getBoundingClientRect().right")).to be <= 320
    expect(date_group).to have_css('a[aria-label="Next calendar period"][href]')
    tabs.find('[role="radio"]', text: "Week", exact_text: true).send_keys(:space)
    expect(page).to have_css('.notae-upstream-segments [role="radio"][aria-checked="true"]', text: "Week", wait: 8)
  end

  it "keeps the Nota toolbar in place when its menus open" do
    nota = workspace.pages.create!(title: "Untitled", created_by: user)
    visit page_path(workspace_slug: workspace.slug, id: nota)
    topbar = find(".notae-topbar[data-glass-ready]", wait: 15)
    expect(topbar).to have_css('[data-notae-glass-active="menu"]')
    initial_bounds = topbar.evaluate_script("this.getBoundingClientRect().toJSON()")

    {
      "Actions" => "actions",
      "Options" => "options",
      "Page comments" => "comments"
    }.each do |label, menu|
      trigger = topbar.find(%(summary[aria-label="#{label}"]))
      trigger.click
      expect(topbar).to have_css(".notae-#{menu}-menu[open] .notae-#{menu}-panel")
      expect(topbar.evaluate_script("this.getBoundingClientRect().toJSON()")).to eq(initial_bounds)
      trigger.click
      expect(topbar).to have_no_css(".notae-#{menu}-menu[open]")
      expect(topbar.evaluate_script("this.getBoundingClientRect().toJSON()")).to eq(initial_bounds)
    end
  end

  it "creates a Debug Tech Checklist from the upstream Templates dropdown" do
    nota = workspace.pages.create!(title: "Untitled", created_by: user)
    visit page_path(workspace_slug: workspace.slug, id: nota)

    topbar = find(".notae-topbar[data-glass-ready]", wait: 15)
    templates = topbar.find('[data-notae-glass-active="menu"] button', text: "Templates", wait: 10)
    initial_bounds = topbar.evaluate_script("this.getBoundingClientRect().toJSON()")
    templates.send_keys(:enter)
    checklist = find('[role="menuitem"]', text: "Debug Tech Checklist")
    expect(topbar.evaluate_script("this.getBoundingClientRect().toJSON()")).to eq(initial_bounds)
    checklist.send_keys(:enter)
    expect(page).to have_text("HCO PL 23 AUG 79R, Iss II, rev 24 Jun 88, DEBUG TECH CHECKLIST")
    expect(nota.reload.title).to eq("Debug Tech Checklist")
  end
end
