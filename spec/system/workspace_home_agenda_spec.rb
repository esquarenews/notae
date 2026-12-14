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
    last.update!(title: "A long production task with enough text to fill multiple lines on mobile")
    home_path = workspace_path(workspace.slug, show_home: 1)
    visit home_path
    expect(page).to have_css(".notae-home-task", count: 30)
    expect(page).to have_no_css(".notae-home-task button")
    select "Hold", from: "status_db_row_#{last.id}"
    select "Done", from: "status_db_row_#{first.id}"
    expect(page).to have_css("#home_task_db_row_#{first.id} [role=status]", text: "Saved")
    expect(page).to have_select("status_db_row_#{last.id}", selected: "Hold")
    expect(page).to have_current_path(home_path)

    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 1, mobile: true)
    mobile_navigation = find('.notae-mobile-tabbar[aria-label="Primary mobile navigation"]')
    expect(find(".notae-content-scroll").evaluate_script("this.getBoundingClientRect().bottom")).to be <=
      mobile_navigation.evaluate_script("this.getBoundingClientRect().top")
    control = find("#status_db_row_#{last.id}")
    expect(control.evaluate_script("this.getBoundingClientRect().right")).to be <= 390
    expect(control.evaluate_script("this.getBoundingClientRect().height")).to be >= 44
    title = find_link(last.title)
    expect(title.evaluate_script("this.scrollWidth > this.clientWidth")).to be(true)
    expect((title.native.location.y - control.native.location.y).abs).to be < 5
    select "Started", from: "status_db_row_#{last.id}"
    expect(page).to have_css("#home_task_db_row_#{last.id} [role=status]", text: "Saved")
    refresh
    expect(page).to have_select("status_db_row_#{first.id}", selected: "Done")
    expect(page).to have_select("status_db_row_#{last.id}", selected: "Started")
    find(".notae-home-task-lists").click_link(list.name)
    cell = first.db_cells.find_by!(db_property: field)
    expect(page).to have_select("db_cell_#{cell.id}_value_text", selected: "done", visible: :all)
  end

  it "uses the saved clock on Home, the calendar and the compact calendar" do
    # Keep the account's Melbourne day even on a computer in a different zone.
    user.update!(auto_time_zone: false)
    page.driver.browser.execute_cdp("Emulation.setTimezoneOverride", timezoneId: "UTC")
    calendar = workspace.kalendarium_calendars.create!(name: "Calendar", created_by: user, time_zone: user.time_zone)
    start = Time.current.in_time_zone(user.time_zone).change(hour: 14, min: 30)
    calendar.kalendarium_events.create!(workspace:, created_by: user, updated_by: user, title: "Afternoon",
                                        starts_at_utc: start, ends_at_utc: start + 1.hour)
    visit workspace_preferences_path(workspace_slug: workspace.slug)
    find("label[for=user_use_24_hour_clock]").click
    expect(page).to have_css("body[data-clock-format='12']")
    expect(user.reload.use_24_hour_clock).to be(false)
    expect(user.time_zone).to eq("Australia/Melbourne")
    visit workspace_path(workspace.slug, show_home: 1)
    expect(page).to have_css(".notae-home-agenda-time", text: "2:30 PM")
    [ nil, "1" ].each do |widget|
      visit kalendarium_path(workspace_slug: workspace.slug, view: "day", date: start.to_date, widget:)
      expect(page).to have_css(".notae-kalendarium-time-hour", text: "12:00 AM")
      expect(page).to have_css(".notae-kalendarium-event-time-line", text: "2:30 PM - 3:30 PM")
      expect(page).to have_css(".notae-kalendarium-now-line-label", text: /Now \d+:\d+ [AP]M/)
    end
  end

  it "receives events, task additions and status changes from a second signed-in browser without a reload" do
    calendar = workspace.kalendarium_calendars.create!(name: "Shared", created_by: user, time_zone: user.time_zone)
    list = workspace.databases.create!(name: "Release tasks", applied_template_name: "Tasks", show_on_home: true)
    list.db_properties.create!(workspace:, name: "Status", property_type: "select")
    home = workspace_path(workspace.slug, show_home: 1)
    visit home
    expect(page).to have_text("No events on your calendars today.")
    page.execute_script("window.homeStillOpen = true")
    using_session(:second_browser) do
      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: "password123"
      click_button "Sign in"
      expect(page).to have_no_field("Password")
      visit home
      expect(page).to have_text(list.name)
      start = Time.current.in_time_zone(user.time_zone).beginning_of_day
      submit_from_browser(kalendarium_events_path(workspace_slug: workspace.slug),
                          kalendarium_event: { title: "New deadline", kalendarium_calendar_id: calendar.id,
                                               starts_at_local: start.iso8601, ends_at_local: start.tomorrow.iso8601, all_day: "1" })
    end
    expect(page).to have_css(".notae-home-agenda-list", text: "New deadline", wait: 8)
    using_session(:second_browser) do
      submit_from_browser(database_db_rows_path(workspace_slug: workspace.slug, database_id: list.id), db_row: { title: "Review draft" })
    end
    expect(page).to have_css(".notae-home-task", text: "Review draft", wait: 8)
    control = "status_db_row_#{list.db_rows.sole.id}"
    select "Hold", from: control
    expect(page).to have_css(".notae-home-task-feedback", text: "Saved")
    using_session(:second_browser) do
      expect(page).to have_select(control, selected: "Hold", wait: 8)
      select "Done", from: control
      expect(page).to have_css(".notae-home-task-feedback", text: "Saved")
    end
    expect(page).to have_select(control, selected: "Done", wait: 8)
    expect(page.evaluate_script("window.homeStillOpen")).to be(true)
  ensure
    using_session(:second_browser) { page.quit }
  end

  it "keeps the last quick selection and restores it when a later save fails" do
    list = workspace.databases.create!(name: "Downloads", applied_template_name: "Tasks", show_on_home: true)
    field = list.db_properties.create!(workspace:, name: "Status", property_type: "select")
    task = list.db_rows.create!(workspace:, title: "Check audio")
    visit workspace_path(workspace.slug, show_home: 1)
    control = find(".notae-home-task-form select")
    page.execute_script(<<~JS, control)
      const select = arguments[0]
      for (const value of ["started", "hold", "done"]) {
        select.value = value
        select.dispatchEvent(new Event("change", { bubbles: true }))
      }
    JS
    expect(page).to have_css(".notae-home-task-feedback", text: "Saved")
    expect(task.db_cells.find_by!(db_property: field).value_text).to eq("done")

    page.execute_script("arguments[0].add(new Option('Invalid', 'invalid'))", control)
    control.select("Invalid")
    expect(page).to have_css(".notae-home-task-feedback", text: "Couldn’t save")
    expect(page).to have_select(control[:id], selected: "Done")
    expect(task.db_cells.find_by!(db_property: field).value_text).to eq("done")
  end

  def submit_from_browser(path, params)
    result = page.evaluate_async_script(<<~JS, path, params.to_query)
      const [url, params, done] = arguments
      fetch(url, { method: "POST", body: new URLSearchParams(params),
        headers: { "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content || "" } })
        .then(response => done(response.status))
    JS
    expect(result).to eq(200)
  end
end
