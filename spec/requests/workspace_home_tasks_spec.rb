require "rails_helper"

RSpec.describe "Tasks on workspace Home", type: :request do
  let(:workspace) { Workspace.create!(name: "Planning", slug: "planning") }
  let(:user) { User.create!(email: "home-tasks@example.com", password: "password123") }
  let!(:membership) { Membership.create!(workspace:, user:, role: :member) }
  let(:list) { workspace.databases.create!(name: "Weekly", applied_template_name: "Tasks", show_on_home: true) }
  let!(:status) { list.db_properties.create!(workspace:, name: "Status", property_type: "select", select_options_list: [ "In review" ]) }
  let!(:task) { list.db_rows.create!(workspace:, title: "Record interview", position: 10) }

  before { sign_in user }

  def home_tasks
    get workspace_path(workspace.slug, show_home: 1)
    expect(response).to have_http_status(:ok)
    Nokogiri::HTML(response.body).at_css('[aria-labelledby="home-task-lists-title"]')
  end

  def change_status(value, grid: list, row: task)
    patch home_task_status_path(workspace_slug: workspace.slug, database_id: grid.id, row_id: row.id), params: { status: value }
  end

  it "renders active task titles in grid order, including older status names and custom options" do
    early = list.db_rows.create!(workspace:, title: "Book studio", position: 5)
    early.db_cells.create!(db_property: status, value_text: "In progress")
    list.db_rows.create!(workspace:, title: "Archived interview", position: 20, archived_at: Time.current)
    second = workspace.databases.create!(name: "Writing", applied_template_name: "Tasks", show_on_home: true)
    second.db_rows.create!(workspace:, title: "Draft script")
    lists = home_tasks
    expect(lists.css(".notae-home-task-title").map(&:text)).to eq([ early.title, task.title, "Draft script" ])
    expect(lists.at_css("select[aria-label='Status for Book studio'] option[selected]").text).to eq("Started")
    expect(lists.css("select[aria-label='Status for Record interview'] option").map(&:text)).to include("No status", "Done", "In review")
    expect(lists.css("select").size).to eq(2)
  end

  it "locates a linked task after a page of earlier rows is added, preserving the grid's saved view" do
    config = { "sort_property_id" => DatabaseView::NAME_SORT_KEY, "filter_property_id" => status.id, "filter_value" => "done" }
    view = list.database_views.create!(name: "Completed", created_by: user, view_type: :table, default: true, config_json: config)
    link = home_tasks.at_css(".notae-home-task-title")["href"]
    list.rows_per_page.times { |i| list.db_rows.create!(workspace:, title: "Z #{i}", position: 1) }

    get link
    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).at_css("#row_#{task.id}")).to be_present
    expect(view.reload.config_json).to eq(config)
    get database_path(workspace_slug: workspace.slug, id: list)
    expect(Nokogiri::HTML(response.body).at_css("#row_#{task.id}")).to be_nil
  end

  it "creates a missing status cell, saves to the same grid cell on retries and maintains the grid's done styling" do
    2.times { change_status("done") }
    expect(response).to redirect_to(workspace_path(workspace.slug, show_home: 1, anchor: "home_task_db_row_#{task.id}"))
    expect(task.db_cells.where(db_property: status).pluck(:value_text)).to eq([ "done" ])
    expect(task.reload.row_text_color).to eq("gray")
    expect(home_tasks.at_css("select option[selected]").text).to eq("Done")

    change_status("in review")
    expect(task.reload.row_text_color).to eq("default")
    expect(task.db_cells.sole.value_text).to eq("in review")
    change_status("made up")
    expect(flash[:alert]).to include("Choose a status")
    expect(task.db_cells.sole.value_text).to eq("in review")
    change_status("")
    expect(task.db_cells.sole.value_text).to eq("")
  end

  it "shows read-only statuses and prevents edits for guests and locked grids" do
    cell = task.db_cells.create!(db_property: status, value_text: "hold")
    membership.update!(role: :guest)
    expect(home_tasks.at_css(".notae-home-task-status").text).to eq("Hold")
    expect(home_tasks.css("form")).to be_empty
    change_status("done")
    expect(cell.reload.value_text).to eq("hold")

    membership.update!(role: :owner)
    list.update!(locked: true)
    expect(home_tasks.css("form")).to be_empty
    change_status("done")
    expect(flash[:alert]).to include("Grid is locked")
    expect(cell.reload.value_text).to eq("hold")
  end

  it "rejects a row submitted under another grid" do
    other = workspace.databases.create!(name: "Other tasks", applied_template_name: "Tasks", show_on_home: true)
    change_status("done", grid: other)
    expect(response).to have_http_status(:not_found)
    expect(task.db_cells).to be_empty
  end

  it "rejects an archived task" do
    task.archive!
    change_status("done")
    expect(response).to have_http_status(:not_found)
    expect(task.db_cells).to be_empty
  end

  [ { show_on_home: false }, { permission_mode: :private_database }, { applied_template_name: "Timesheet" } ].each do |attributes|
    it "excludes a grid with #{attributes} from Home and rejects status writes" do
      list.update!(attributes)
      expect(home_tasks.text).not_to include(task.title)
      change_status("done")
      expect(response).to have_http_status(:not_found)
      expect(task.db_cells).to be_empty
    end
  end

  it "rejects writes after a list is archived" do
    list.update!(archived_at: Time.current)
    change_status("done")
    expect(response).to have_http_status(:not_found)
    expect(task.db_cells).to be_empty
  end
end
