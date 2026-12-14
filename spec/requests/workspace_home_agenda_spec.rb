require "rails_helper"

RSpec.describe "Workspace Home agenda", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "agenda-member@example.com", password: "password123", time_zone: "Australia/Melbourne") }
  let(:workspace) { Workspace.create!(name: "Studio", slug: "studio") }
  let(:membership) { Membership.create!(workspace: workspace, user: user, role: :member) }

  before do
    membership
    sign_in user
  end

  def calendar(name, **attributes)
    KalendariumCalendar.create!(workspace:, created_by: user, name:, time_zone: user.time_zone, **attributes)
  end

  def event(calendar, title, start, finish, **attributes)
    calendar.kalendarium_events.create!(workspace: calendar.workspace, title:, starts_at_utc: start, ends_at_utc: finish,
                                        created_by: user, updated_by: user, **attributes)
  end

  def home
    get workspace_path(workspace.slug, show_home: 1)
    expect(response).to have_http_status(:ok)
    Nokogiri::HTML(response.body)
  end

  def task_lists
    home.at_css('[aria-labelledby="home-task-lists-title"]')
  end

  it "shows all-day, recurring and overlapping appointments in the viewer’s local day across visible calendars" do
    travel_to(Time.utc(2026, 10, 3, 15)) do
      # The Melbourne day containing this UTC instant is October 4 and lasts 23 hours.
      start = Time.utc(2026, 10, 3, 14)
      finish = Time.utc(2026, 10, 4, 13)
      team = calendar("Team")
      personal = calendar("Personal")
      event(team, "Studio day", start, finish, all_day: true)
      event(team, "Overnight edit", start - 2.hours, start + 1.hour)
      event(personal, "Daily review", start - 1.day + 9.hours, start - 1.day + 10.hours, rrule: "FREQ=DAILY")
      event(team, "Last check", finish - 30.minutes, finish)
      event(team, "Yesterday only", start - 1.hour, start)
      event(team, "Tomorrow only", finish, finish + 1.hour)
      event(team, "Cancelled meeting", start, start + 1.hour, status: "cancelled")
      event(calendar("Disabled", enabled: false), "Hidden appointment", start, start + 1.hour)

      agenda = home.at_css('[aria-labelledby="home-agenda-title"]')
      expect(agenda.css("li strong").map(&:text)).to eq([ "Studio day", "Overnight edit", "Daily review", "Last check" ])
      expect(agenda.text).to include("Sunday, 4 October", "All day", "Personal", "Team", "23:30", "09:00")
      expect(agenda.at_css("a")["href"]).to eq(kalendarium_path(workspace_slug: workspace.slug, view: "day", date: "2026-10-04"))
    end
  end

  it "shows the entire day in order without a disclosure, using the chosen clock" do
    user.update!(use_24_hour_clock: false)
    cal = calendar("Sessions")
    start = Time.current.in_time_zone(user.time_zone).beginning_of_day + 8.hours
    7.times { |i| event(cal, "Session #{i + 1}", start + i.hours, start + i.hours + 30.minutes) }

    agenda = home.at_css('[aria-labelledby="home-agenda-title"]')
    expect(agenda.css("> ol strong").map(&:text)).to eq((1..7).map { |i| "Session #{i}" })
    expect(agenda.at_css("details")).to be_nil
    expect(agenda.text).to include("8:00 AM", "12:00 PM", "2:30 PM")
  end

  it "honours saved calendar selections and does not reveal events from unrelated workspaces" do
    selected = calendar("Selected")
    hidden = calendar("Filtered")
    elsewhere = Workspace.create!(name: "Elsewhere", slug: "elsewhere")
    other = calendar("Other workspace", workspace: elsewhere)
    [ selected, hidden, other ].each { |cal| event(cal, cal.name, Time.current, 1.hour.from_now) }
    filters = { "calendar_selection" => { "mode" => "all_except", "ids" => [ hidden.id ] } }
    membership.update!(calendar_preferences_json: filters)

    expect(home.css(".notae-home-agenda-list strong").map(&:text)).to eq([ selected.name ])
    expect(membership.reload.calendar_preferences).to eq(filters)
    membership.update!(calendar_preferences_json: { calendar_selection: { mode: "none" } })
    expect(home.css(".notae-home-agenda-list li")).to be_empty
  end

  it "refreshes only the current member's visible cards and skips unchanged versions" do
    selected = calendar("Selected")
    hidden = calendar("Disabled", enabled: false)
    version = home.at_css(".notae-home-today")["data-version"]
    path = workspace_today_path(workspace_slug: workspace.slug)
    event(hidden, "Hidden", Time.current, 1.hour.from_now)
    get path, headers: { "X-Home-Version" => version }
    expect(response).to have_http_status(:no_content)
    event(selected, "Visible", Time.current, 1.hour.from_now)
    get path, headers: { "X-Home-Version" => version }
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("<body", "Hidden")
    dom = Nokogiri::HTML(response.body)
    expect(dom.css(".notae-home-agenda-list strong").map(&:text)).to eq([ "Visible" ])
    expect(dom.at_css(".notae-home-today")["data-version"]).not_to eq(version)
    membership.destroy!
    get path
    expect(response).to have_http_status(:not_found)
  end

  it "adds and removes an existing Tasks grid, counts active rows and respects list visibility" do
    list = workspace.databases.create!(name: "Production", applied_template_name: "Tasks")
    list.db_rows.create!(workspace:, title: "Edit", position: 1)
    list.db_rows.create!(workspace:, title: "Archived", position: 2, archived_at: Time.current)
    other_user = User.create!(email: "agenda-other@example.com", password: "password123")
    workspace.databases.create!(name: "Private list", created_by: other_user, permission_mode: :private_database, applied_template_name: "Tasks", show_on_home: true)
    workspace.databases.create!(name: "Archived list", archived_at: Time.current, applied_template_name: "Tasks", show_on_home: true)
    other_workspace = Workspace.create!(name: "Other studio", slug: "other-studio")
    Membership.create!(user:, workspace: other_workspace, role: :owner)
    other_workspace.databases.create!(name: "Another list", applied_template_name: "Tasks", show_on_home: true)

    expect(task_lists.css("li")).to be_empty
    path = database_path(workspace_slug: workspace.slug, id: list)
    patch path, params: { database: { show_on_home: "true" } }
    expect(list.reload).to be_show_on_home
    lists = task_lists
    expect(lists.css("li strong").map(&:text)).to eq([ "Production" ])
    expect(lists.at_css("li a")["href"]).to eq(path)
    expect(lists.at_css("li small").text).to eq("1 task")

    patch path, params: { database: { show_on_home: "false" } }
    expect(task_lists.css("li")).to be_empty
  end

  it "offers new and converted Tasks grids the same opt-in setting" do
    post databases_path(workspace_slug: workspace.slug), params: { template: "tasks", database: { name: "Launch checklist" } }
    created = workspace.databases.find_by!(name: "Launch checklist")
    converted = workspace.databases.create!(name: "Follow-ups")
    post taskify_database_path(workspace_slug: workspace.slug, id: converted)

    [ created, converted ].each do |list|
      get database_path(workspace_slug: workspace.slug, id: list)
      document = Nokogiri::HTML(response.body)
      switch = document.at_css('.notae-topbar-actions button[role="switch"]')
      expect(switch.text).to include("Show on Home")
      expect(switch["aria-checked"]).to eq("false")
      expect(document.css("button.notae-home-list-switch").size).to eq(1)
      patch database_path(workspace_slug: workspace.slug, id: list), params: { database: { show_on_home: true } }
    end
    expect(task_lists.css("li strong").map(&:text)).to eq([ "Follow-ups", "Launch checklist" ])
  end

  it "keeps the switch outside the embedded Tasks grid preview" do
    list = workspace.databases.create!(name: "Embedded tasks", applied_template_name: "Tasks")
    get database_path(workspace_slug: workspace.slug, id: list, embedded: 1)

    document = Nokogiri::HTML(response.body)
    expect(document.at_css(".notae-home-list-switch")).to be_nil
  end

  it "supports older Tasks grids and prevents pinning ordinary grids, locked grids and guest edits" do
    legacy = workspace.databases.create!(name: "Legacy")
    Database::TASK_TEMPLATE_PROPERTIES.each_with_index do |(name, type), index|
      legacy.db_properties.create!(workspace:, name:, property_type: type, position: index + 1)
    end
    ordinary = workspace.databases.create!(name: "Tasks")
    locked = workspace.databases.create!(name: "Locked", applied_template_name: "Tasks", locked: true)
    [ legacy, ordinary, locked ].each do |list|
      patch database_path(workspace_slug: workspace.slug, id: list), params: { database: { show_on_home: "true" } }
    end
    expect(task_lists.css("li strong").map(&:text)).to eq([ "Legacy" ])
    expect(ordinary.reload).not_to be_show_on_home
    expect(locked.reload).not_to be_show_on_home
    membership.update!(role: :guest)
    get database_path(workspace_slug: workspace.slug, id: legacy)
    expect(Nokogiri::HTML(response.body).at_css(".notae-home-list-switch")).to be_nil
    patch database_path(workspace_slug: workspace.slug, id: legacy), params: { database: { show_on_home: "false" } }
    expect(legacy.reload).to be_show_on_home
  end
end
