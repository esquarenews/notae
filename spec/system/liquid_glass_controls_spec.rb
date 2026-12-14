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
    expect(page).to have_css('.notae-toaster [data-glass-toast]', text: "Preferences updated.")
    expect(user.reload.reduce_ai_loader_motion).to be(true)
  end

  it "keeps native choices and Rails status messages available when effects are off" do
    user.update!(glass_intensity: 0)
    visit workspace_preferences_path(workspace_slug: workspace.slug)
    select "Sunday", from: "Start week on"
    expect(page).to have_css('#settings_flash_messages [role="status"]', text: "Preferences updated.")
    expect(page).to have_no_css(".notae-toaster, .notae-upstream-select")
    expect(user.reload.start_week_on_monday).to be(false)
  end

  it "styles the native Home picker while preserving keyboard selection and autosave" do
    list = workspace.databases.create!(name: "Editorial list", applied_template_name: "Tasks", show_on_home: true)
    field = list.db_properties.create!(workspace:, name: "Status", property_type: "select")
    task = list.db_rows.create!(workspace:, title: "Final review")
    visit workspace_path(workspace.slug, show_home: 1)
    control = find(".notae-home-task-form select")
    if page.evaluate_script("CSS.supports('appearance: base-select') && CSS.supports('selector(select::picker(select))')")
      expect(control.evaluate_script("getComputedStyle(this).appearance")).to eq("base-select")
      control.click
      expect(page).to have_css(".notae-home-task-form select:open")
      page.driver.browser.action.send_keys(:end, :enter).perform
    else
      control.select("Done")
    end
    expect(page).to have_css(".notae-home-task-feedback", text: "Saved")
    expect(task.db_cells.find_by!(db_property: field).value_text).to eq("done")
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
