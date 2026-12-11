require "rails_helper"
require "capybara/rspec"
require "warden/test/helpers"

RSpec.describe "Choosing Home task lists", type: :system do
  include Warden::Test::Helpers

  let(:user) { User.create!(email: "home-switch@example.com", password: "password123", time_zone: "Australia/Melbourne") }
  let(:workspace) { Workspace.create!(name: "Editorial", slug: "editorial") }

  before do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ]
    Membership.create!(user:, workspace:, role: :owner)
    login_as user, scope: :user
  end

  after { Warden.test_reset! }

  it "keeps mobile Home accessible when the desktop assistant finishes loading after a resize" do
    panel_path = workspace_ai_assistant_panel_path(workspace_slug: workspace.slug)
    page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: <<~JS)
      const originalFetch = window.fetch
      window.fetch = async function(request, ...args) {
        const url = new URL(request.url || request, location.href)
        if (url.pathname === #{panel_path.to_json}) {
          await new Promise(resolve => { window.releaseAssistantRequest = resolve })
        }
        return originalFetch.call(this, request, ...args)
      }
    JS

    visit workspace_path(workspace.slug, show_home: 1)
    expect(page).to have_css("turbo-frame[src*='#{panel_path}']")
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 1, mobile: true)
    expect(page).to have_css(".notae-shell.is-mobile-viewport")
    page.execute_script("window.releaseAssistantRequest()")
    expect(page).to have_css(".notae-shell.is-ai-compact-viewport")
    expect(page).to have_no_css(".notae-shell.is-ai-rail-overlay-open")
    find('button[aria-label="Open AI assistant"]').click
    expect(page).to have_css(".notae-shell.is-ai-rail-overlay-open")
  end

  it "pins a Tasks grid with the keyboard, opens it from Home on mobile, and removes it again" do
    list = workspace.databases.create!(name: "December production", applied_template_name: "Tasks")
    calendar = workspace.kalendarium_calendars.create!(name: "Editorial", created_by: user, time_zone: user.time_zone)
    today = Time.current.in_time_zone(user.time_zone).beginning_of_day
    calendar.kalendarium_events.create!(workspace:, created_by: user, updated_by: user, title: "Review the next edition",
                                        all_day: true, starts_at_utc: today, ends_at_utc: today.tomorrow)
    path = database_path(workspace_slug: workspace.slug, id: list)
    visit path
    expect(page).to have_css(".notae-shell:not(.is-layout-hydrating)")
    switch = find('.notae-topbar-actions [role="switch"][aria-checked="false"]', text: "Show on Home")
    switch.send_keys(:space)
    expect(page).to have_css('[role="switch"][aria-checked="true"]', text: "Show on Home", wait: 8)

    visit workspace_path(workspace.slug, show_home: 1)
    agenda = find('section[aria-labelledby="home-agenda-title"]')
    lists = find('section[aria-labelledby="home-task-lists-title"]')
    expect(agenda).to have_text("Review the next edition")
    expect(lists).to have_link("December production", href: path)
    expect(lists.native.location.x).to be > agenda.native.location.x

    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 1, mobile: true)
    visit workspace_path(workspace.slug, show_home: 1)
    expect(page).to have_css(".notae-shell.is-mobile-viewport")
    agenda = find('section[aria-labelledby="home-agenda-title"]')
    lists = find('section[aria-labelledby="home-task-lists-title"]')
    expect(lists.native.location.y).to be > agenda.native.location.y
    expect(lists.evaluate_script("this.getBoundingClientRect().right")).to be <= 390
    lists.click_link("December production")
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 320, height: 844, deviceScaleFactor: 1, mobile: true)
    switch = find('.notae-topbar-actions [role="switch"][aria-checked="true"]', text: "Show on Home")
    expect(switch.evaluate_script("this.getBoundingClientRect().right")).to be <= 320
    expect(switch.evaluate_script("this.getBoundingClientRect().height")).to be >= 44
    title = find(".notae-topbar-title")
    comments = find(".notae-topbar-actions .notae-comments-trigger")
    expect(title.evaluate_script("this.getBoundingClientRect().width")).to be >= 32
    expect(title.evaluate_script("this.getBoundingClientRect().right")).to be <= comments.evaluate_script("this.getBoundingClientRect().left")
    switch.click
    expect(page).to have_css('[role="switch"][aria-checked="false"]', text: "Show on Home", wait: 8)
    visit workspace_path(workspace.slug, show_home: 1)
    expect(page).to have_text("No task lists on Home yet.")
  end

  it "saves individual statuses from desktop and mobile Home and shows the changes in the grid" do
    list = workspace.databases.create!(name: "Weekly checklist", applied_template_name: "Tasks", show_on_home: true)
    field = list.db_properties.create!(workspace:, name: "Status", property_type: "select")
    tasks = 30.times.map { |i| list.db_rows.create!(workspace:, title: "Task #{i + 1}") }
    first, last = tasks.first, tasks.last
    home_path = workspace_path(workspace.slug, show_home: 1)
    visit home_path
    expect(page).to have_css(".notae-home-task", count: 30)
    select "Hold", from: "status_db_row_#{last.id}"
    select "Done", from: "status_db_row_#{first.id}"
    find("button[aria-label='Save status for #{first.title}']").click
    expect(page).to have_css("#home_task_db_row_#{first.id} [role=status]", text: "Saved")
    expect(page).to have_select("status_db_row_#{last.id}", selected: "Hold")
    expect(page).to have_current_path(home_path)

    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 1, mobile: true)
    mobile_navigation = find('.notae-mobile-tabbar[aria-label="Primary mobile navigation"]')
    expect(find(".notae-content-scroll").evaluate_script("this.getBoundingClientRect().bottom")).to be <=
      mobile_navigation.evaluate_script("this.getBoundingClientRect().top")
    save = find("button[aria-label='Save status for #{last.title}']")
    expect(save.evaluate_script("this.getBoundingClientRect().right")).to be <= 390
    expect(save.evaluate_script("this.getBoundingClientRect().height")).to be >= 44
    save.click
    expect(page).to have_css("#home_task_db_row_#{last.id} [role=status]", text: "Saved")
    refresh
    expect(page).to have_select("status_db_row_#{first.id}", selected: "Done")
    expect(page).to have_select("status_db_row_#{last.id}", selected: "Hold")
    find(".notae-home-task-lists").click_link(list.name)
    cell = first.db_cells.find_by!(db_property: field)
    expect(page).to have_select("db_cell_#{cell.id}_value_text", selected: "done", visible: :all)
  end
end
