require "rails_helper"

RSpec.describe WorkspaceHomeChannel, type: :channel do
  let(:user) { User.create!(email: "home-stream@example.com", password: "password123") }
  let(:workspace) { Workspace.create!(name: "Live", slug: "live") }
  let(:stream) { described_class.stream_name(workspace.id) }

  before { stub_connection current_user: user }

  it "rejects a subscriber outside the workspace" do
    subscribe(workspace_id: workspace.id)
    expect(subscription).to be_rejected
  end

  it "signals changes to members without sending private event or task data" do
    Membership.create!(workspace:, user:, role: :member)
    subscribe(workspace_id: workspace.id)
    expect(subscription).to have_stream_from(stream)
    calendar = workspace.kalendarium_calendars.create!(name: "Private", created_by: user)
    event = calendar.kalendarium_events.new(workspace:, created_by: user, updated_by: user, title: "Private meeting",
                                            starts_at_utc: Time.current, ends_at_utc: 1.hour.from_now)
    expect { event.save! }.to have_broadcasted_to(stream).with(type: "refresh")
    expect { event.update!(last_synced_at: Time.current) }.not_to have_broadcasted_to(stream)
    expect { event.update!(title: "Rescheduled") }.to have_broadcasted_to(stream)
    expect { event.destroy! }.to have_broadcasted_to(stream)

    list = workspace.databases.create!(name: "Checklist", applied_template_name: "Tasks")
    field = list.db_properties.create!(workspace:, name: "Status", property_type: "select")
    expect { list.db_rows.create!(workspace:, title: "Unlisted") }.not_to have_broadcasted_to(stream)
    expect { list.update!(show_on_home: true) }.to have_broadcasted_to(stream)
    row = list.db_rows.new(workspace:, title: "Private task")
    expect { row.save! }.to have_broadcasted_to(stream).with(type: "refresh")
    expect { row.db_cells.create!(db_property: field, value_text: "done") }.to have_broadcasted_to(stream)
    expect { row.archive! }.to have_broadcasted_to(stream)
    expect { list.update!(show_on_home: false) }.to have_broadcasted_to(stream)
  end
end
