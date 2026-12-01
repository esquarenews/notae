require "rails_helper"
require "capybara/rspec"
require "warden/test/helpers"

RSpec.describe "Responsive workspace navigation", type: :system do
  include Warden::Test::Helpers

  let(:user) { User.create!(email: "workspace-navigation@example.com", password: "password123") }
  let(:workspace) { Workspace.create!(name: "Editorial", slug: "editorial") }

  before do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ]
    Membership.create!(user: user, workspace: workspace, role: :owner)
    login_as user, scope: :user
  end

  after { Warden.test_reset! }

  def phone_viewport
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 1, mobile: true)
  end

  it "keeps a long editable title visible as the workspace width changes" do
    title = "December editorial planning and production schedule for all teams"
    nota = Page.create!(workspace: workspace, created_by: user, title: title)
    visit page_path(workspace_slug: workspace.slug, id: nota)
    expect(page).to have_css(".notae-shell:not(.is-layout-hydrating)")

    [ 1440, 1024 ].each do |width|
      page.current_window.resize_to(width, 900)
      field = find("textarea[aria-label='Page title']")
      expect(field.value).to eq(title)
      expect(field).to match_css(".notae-page-title-input") { |input|
        input.evaluate_script("this.scrollWidth <= this.clientWidth + 1 && this.scrollHeight <= this.clientHeight + 1")
      }
    end
  end

  it "lets keyboard users skip navigation on desktop, open and leave it on a phone" do
    visit workspace_path(workspace.slug)
    expect(page).to have_css(".notae-shell:not(.is-layout-hydrating)")
    page.send_keys(:tab)
    expect(page).to have_css(".notae-skip-link:focus")
    page.send_keys(:enter)
    expect(page).to have_css("main:focus")

    phone_viewport
    find("button[aria-label='Workspace navigation']").click
    expect(page).to have_css(".notae-sidebar-close:focus")
    expect(page).to have_css(".notae-mobile-toggle[aria-expanded=true]")
    page.send_keys(:escape)
    expect(page).to have_css(".notae-mobile-toggle[aria-expanded=false]:focus")
    expect(page).to have_no_css(".notae-sidebar", visible: true)
    within("nav[aria-label='Primary mobile navigation']") { click_link "Search" }
    expect(page).to have_css("nav[aria-label='Primary mobile navigation'] a[aria-current=page]", text: "Search")
    expect(page).to have_css("input[type=search][aria-label='Search workspace content']")
    expect(page).to have_no_css("[data-pwa-target=installPrompt]", visible: :all)
  end

  it "keeps calendar filters available and lets phone users jump to the schedule" do
    phone_viewport
    visit kalendarium_path(workspace_slug: workspace.slug)
    expect(page).to have_css(".notae-calendar-options:not([open])")
    find("summary", text: "Calendar options").click
    expect(page).to have_css(".notae-calendar-options[open] .notae-kalendarium-filter-controls")
    click_link "Jump to schedule"
    expect(page).to have_css("#calendar-schedule:focus")
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
    expect(page).to have_no_css(".notae-calendar-options > summary", visible: true)
    expect(page).to have_css(".notae-calendar-options[open] .notae-kalendarium-filter-controls")
  end

  it "keeps the selected settings beside navigation on desktop and above the fold on tablet" do
    page.current_window.resize_to(1280, 900)
    visit workspace_preferences_path(workspace_slug: workspace.slug)
    expect(page).to have_css(".notae-shell:not(.is-layout-hydrating)")
    heading = find("h2", text: "Appearance")
    expect(heading.evaluate_script("this.getBoundingClientRect().bottom < innerHeight")).to be(true)
    page.current_window.resize_to(920, 900)
    expect(page).to have_css(".notae-settings-mobile-accordion:not([open]) summary")
    expect(heading.evaluate_script("this.getBoundingClientRect().bottom < innerHeight")).to be(true)
  end

  it "fits the meeting capture tools within a narrow phone viewport" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 320, height: 720, deviceScaleFactor: 1, mobile: true)
    visit workspace_meetings_path(workspace_slug: workspace.slug)
    expect(page).to have_css(".notae-shell.is-mobile-viewport")
    main = find("main")
    expect(main.evaluate_script("this.scrollWidth")).to be <= main.evaluate_script("this.clientWidth")
    expect(page).to have_button("Generate extension token")
  end

  it "lets a phone user filter the library and open a matching document" do
    note = Page.create!(workspace: workspace, created_by: user, title: "Editorial brief")
    Database.create!(workspace: workspace, name: "Editorial schedule")
    phone_viewport
    visit workspace_library_path(workspace_slug: workspace.slug)
    find("summary", text: "Filters").click
    within(".notae-library-popover[open]") do
      select "Notarum", from: "Document type"
      click_button "Apply filters"
    end
    expect(page).to have_link("Editorial brief")
    expect(page).to have_no_css(".notae-library-table a", text: "Editorial schedule")
    find(".notae-library-table").click_link("Editorial brief")
    expect(page).to have_current_path(page_path(workspace_slug: workspace.slug, id: note))
  end
end
