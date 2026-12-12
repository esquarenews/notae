require "rails_helper"
require "capybara/rspec"
require "warden/test/helpers"

RSpec.describe "Calendar event locations", type: :system do
  include Warden::Test::Helpers

  after { Warden.test_reset! }

  let(:address) { "42 Example St\nExampleton, VIC, Australia" }
  let(:start) { 2.days.from_now.utc.change(hour: 10) }
  let(:workspace) { Workspace.create!(name: "Calendar", slug: "calendar-location") }

  before do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ]
    user = User.create!(email: "calendar-location@example.com", password: "password123", time_zone: "UTC")
    Membership.create!(user:, workspace:, role: :owner)
    calendar = workspace.kalendarium_calendars.create!(name: "Visits", created_by: user, time_zone: "UTC")
    calendar.kalendarium_events.create!(
      workspace:, created_by: user, updated_by: user, title: "Site visit", location: address,
      starts_at_utc: start, ends_at_utc: start + 1.hour
    )
    login_as user, scope: :user
  end

  it "keeps lines separate in event details and when editing and saving" do
    visit kalendarium_path(workspace_slug: workspace.slug, view: "day", date: start.to_date)
    find(".notae-kalendarium-event-card", text: "Site visit").send_keys(:enter)
    within("dialog[open].notae-kalendarium-event-modal") do
      expect(find("dd", text: "Exampleton")["innerText"]).to eq(address)
      click_button "Edit"
      location = find_field("Location")
      expect(location.value).to eq(address)
      location.set("#{location.value} (front gate)")
      click_button "Save changes"
    end
    expect(page).to have_no_css("dialog[open].notae-kalendarium-event-modal")
    expect(workspace.kalendarium_events.sole.location.gsub("\r\n", "\n")).to eq("#{address} (front gate)")
  end

  it "pastes the full address into a new quick calendar event without reloading" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 1, mobile: true)
    visit kalendarium_path(workspace_slug: workspace.slug, view: "day", date: start.to_date, widget: "1")
    find(".notae-kalendarium-event-card", text: "Site visit").send_keys(:enter)
    within("dialog[open]") do
      click_button "Edit"
      click_button "Copy"
      find_field("Location").send_keys(:escape)
    end
    click_button "Add event"
    within("dialog[open]") do
      click_button "Paste"
      expect(find_field("Location").value).to eq(address)
    end
  end
end
