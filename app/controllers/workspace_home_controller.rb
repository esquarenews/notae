class WorkspaceHomeController < ApplicationController
  include DatabaseTablePresentation
  include KalendariumVisibleEvents
  include RequestPerformanceInstrumentation

  before_action :authenticate_user!
  before_action :set_workspace
  track_request_performance_for :show

  def show
    authorize @workspace, :show?
    return if redirect_to_requested_brief
    return if open_last_visited_page? && redirect_to_last_visited_page

    @time_greeting = greeting_for(Time.zone.now)
    @hero_banner_period = banner_period_for(Time.zone.now)
    @invitation = Invitation.new
    @new_page = Page.new
    @new_database = Database.new
    @unread_notifications_count = resolve_unread_notifications_count
    @memberships = policy_scope(Membership).where(workspace_id: @workspace.id).includes(:user).order(:created_at)
    @recent_pages = policy_scope(Page)
                    .for_workspace(@workspace)
                    .active
                    .standalone_top_level
                    .includes(cover_image_attachment: :blob)
                    .order(updated_at: :desc)
                    .limit(3)
                    .to_a
    @recent_databases = policy_scope(Database)
                        .for_workspace(@workspace)
                        .active
                        .left_outer_joins(:linked_page)
                        .where(pages: { parent_page_id: nil })
                        .order(updated_at: :desc)
                        .limit(3)
                        .to_a
    load_today
    @pending_agent_actions = resolve_pending_agent_actions
    @can_invite = policy(Invitation.new(workspace: @workspace)).create?
    @can_manage_memberships = @memberships.any? { |membership| policy(membership).update? }
    @audit_events = policy_scope(AuditEvent)
                      .where(workspace_id: @workspace.id)
                      .includes(:actor)
                      .recent_first
                      .limit(15)
  end

  def today
    authorize @workspace, :show?
    load_today
    return head :no_content if request.headers["X-Home-Version"] == @today_version

    render partial: "today"
  end

  private

  def load_today
    @today = Date.current
    load_calendar_sources
    events = visible_calendar_events(range_start: @today.beginning_of_day, range_end: @today.tomorrow.beginning_of_day)
    @agenda_events = prioritize_calendar_day_events(events)
    load_home_tasks
    @today_version = today_version
  end

  def today_version
    # Compare visible content, excluding sync timestamps and per-request form tokens.
    events = @agenda_events.map do |event|
      calendar = event.kalendarium_calendar
      [ event.id, event.title, event.starts_at_utc, event.ends_at_utc, event.all_day?, calendar.name, calendar.color_hex ]
    end
    lists = @home_task_lists.map do |list|
      [ list.id, list.name, list.locked?, policy(list).update?, @status_fields[list.id]&.id ]
    end
    tasks = @tasks_by_list.transform_values { |rows| rows.map { |row| [ row.id, row.title ] } }
    Digest::SHA256.hexdigest([ @today, Time.zone.name, Time.current.zone, current_user.clock_format, events, lists,
                               tasks, @select_options_by_property, @status_by_row.sort ].to_json)
  end

  def load_home_tasks
    @home_task_lists = policy_scope(Database).for_workspace(@workspace).active.where(show_on_home: true)
                         .includes(:db_properties).order(:name).select(&:task_list?)
    list_ids = @home_task_lists.map(&:id)
    rows = DbRow.for_workspace(@workspace).active.where(database_id: list_ids).ordered
    @tasks_by_list = rows.group_by(&:database_id)
    @status_fields = @home_task_lists.to_h { |list| [ list.id, list.task_status_property ] }
    properties = @status_fields.values.compact
    @select_options_by_property = build_select_options_lookup(workspace_id: @workspace.id, properties:)
    @status_by_row = DbCell.for_workspace(@workspace).where(db_row_id: rows.reorder(nil).select(:id), db_property_id: properties.map(&:id))
                       .pluck(:db_row_id, :value_text).to_h.transform_values { |value| normalize_task_status_value(value) }
  end

  def set_workspace
    @workspace = policy_scope(Workspace).find_by!(slug: params[:workspace_slug])
    Billing::AccountCoveredWorkspaceRecovery.new(user: current_user, workspace: @workspace).call if action_name == "show"
  end

  def greeting_for(time)
    hour = time.hour
    return "Good morning" if hour < 12
    return "Good afternoon" if hour < 18

    "Good evening"
  end

  def banner_period_for(time)
    hour = time.hour
    return "morning" if hour < 12
    return "afternoon" if hour < 18

    "evening"
  end

  def open_last_visited_page?
    return false if ActiveModel::Type::Boolean.new.cast(params[:show_home])

    current_user.open_on_start_preference == "last_visited_page"
  end

  def resolve_pending_agent_actions
    return [] unless data_source_available?("agent_actions")

    with_optional_schema_fallback(default: [], feature: "agent action drafts") do
      policy_scope(AgentAction)
        .for_workspace(@workspace)
        .pending
        .recent_first
        .limit(4)
        .to_a
    end
  end

  def redirect_to_requested_brief
    return if params[:knowledge_suggestion_id].blank?

    brief = policy_scope(KnowledgeSuggestion).for_workspace(@workspace).daily_summaries
              .where.not(status: KnowledgeSuggestion::STATUS_DISMISSED).find_by(id: params[:knowledge_suggestion_id])
    redirect_to KnowledgeSuggestions::DestinationResolver.new(suggestion: brief).call if brief
  end

  def redirect_to_last_visited_page
    last_page_id = last_page_visit_store[@workspace.id.to_s]
    return unless last_page_id

    last_page = policy_scope(Page).for_workspace(@workspace).active.find_by(id: last_page_id)
    return unless last_page

    redirect_to page_path(workspace_slug: @workspace.slug, id: last_page.id)
  end

  def resolve_unread_notifications_count
    return 0 unless user_signed_in?

    with_optional_schema_fallback(default: 0, feature: "unread notifications") do
      policy_scope(Notification).unread.count
    end
  end
end
