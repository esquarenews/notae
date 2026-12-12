require "rails_helper"
require "capybara/rspec"
require "warden/test/helpers"

RSpec.describe "Calendar event locations", type: :system do
  include Warden::Test::Helpers

  after { Warden.test_reset! }

  it "keeps lines separate in event details and when editing and saving" do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ]
    user = User.create!(email: "calendar-location@example.com", password: "password123", time_zone: "UTC")
    workspace = Workspace.create!(name: "Calendar", slug: "calendar-location")
    Membership.create!(user:, workspace:, role: :owner)
    calendar = workspace.kalendarium_calendars.create!(name: "Visits", created_by: user, time_zone: "UTC")
    start = 2.days.from_now.utc.change(hour: 10)
    address = "42 Example St\nExampleton, VIC, Australia"
    event = calendar.kalendarium_events.create!(
      workspace:, created_by: user, updated_by: user, title: "Site visit", location: address,
      starts_at_utc: start, ends_at_utc: start + 1.hour
    )
    login_as user, scope: :user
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
    expect(event.reload.location.gsub("\r\n", "\n")).to eq("#{address} (front gate)")
  end
end
