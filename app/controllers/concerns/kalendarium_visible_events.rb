module KalendariumVisibleEvents
  private

  def load_calendar_sources(filters: nil, project_view: false)
    @projects = policy_scope(KalendariumProject).for_workspace(@workspace).active.order(:name).to_a
    @visible_project_ids = resolve_visible_project_ids(@projects, filters:)
    @visible_project_id_set = @visible_project_ids.index_with(true)
    @visible_projects = @projects.select { |project| @visible_project_ids.include?(project.id.to_s) }
    visible_project_calendar_ids = @visible_projects.map(&:kalendarium_calendar_id).compact
    @project_id_by_calendar_id = @projects.each_with_object({}) do |project, index|
      index[project.kalendarium_calendar_id] = project.id if project.kalendarium_calendar_id.present?
    end
    project_calendar_ids = @project_id_by_calendar_id.keys

    @all_calendars = policy_scope(KalendariumCalendar).visible_in_workspace(@workspace).shown_in_kalendarium.order(:name).to_a
    @project_calendars = @all_calendars.select { |calendar| visible_project_calendar_ids.include?(calendar.id) }
    @calendar_filter_calendars = @all_calendars.reject { |calendar| calendar.source_kind == "project" || project_calendar_ids.include?(calendar.id) }
    @selected_calendar_ids = resolve_selected_calendar_ids(@calendar_filter_calendars, filters:)
    @visible_calendars = @calendar_filter_calendars.select { |calendar| @selected_calendar_ids.include?(calendar.id.to_s) }
    @visible_event_calendars = if project_view
      @project_calendars
    else
      (@visible_calendars + @project_calendars).uniq
    end
  end

  def visible_calendar_events(range_start:, range_end:)
    events = event_scope_for_range(range_start, range_end)
    events = events.where(kalendarium_project_id: [ nil, *@visible_project_ids ])
    expand_recurring_events(events.to_a + cross_workspace_task_blockout_events(range_start:, range_end:), range_start:, range_end:)
  end

  def prioritize_calendar_day_events(events)
    events.sort_by do |event|
      starts_local = event.starts_at_utc.in_time_zone(current_user.time_zone)
      [
        event.all_day? ? 0 : 1,
        starts_local,
        event.id
      ]
    end
  end

  def resolve_selected_calendar_ids(calendars, filters:)
    request_filters = filters || {}
    allowed_ids = calendars.map { |calendar| calendar.id.to_s }
    requested_ids = Array(request_filters[:calendar_ids]).map(&:to_s).reject(&:blank?)
    filter_applied = request_filters[:calendar_filter_applied].to_s == "1"

    if filter_applied
      selected = requested_ids & allowed_ids
      persist_selected_calendar_ids(selected, available_ids: allowed_ids)
      return selected
    end

    selected = requested_ids & allowed_ids
    if selected.any?
      persist_selected_calendar_ids(selected, available_ids: allowed_ids)
      return selected
    end

    stored_selection = persisted_selected_calendar_ids(allowed_ids: allowed_ids)
    if stored_selection.any?
      persist_selected_calendar_ids(stored_selection, available_ids: allowed_ids) if filters
      return stored_selection
    end

    if stored_calendar_selection?
      if stale_or_legacy_empty_selection?(allowed_ids: allowed_ids)
        enabled_ids = calendars.select(&:enabled?).map { |calendar| calendar.id.to_s }
        fallback_ids = enabled_ids.any? ? enabled_ids : allowed_ids
        persist_selected_calendar_ids(fallback_ids, available_ids: allowed_ids) if filters
        return fallback_ids
      end

      return []
    end

    enabled = calendars.select(&:enabled?).map { |calendar| calendar.id.to_s }
    enabled.any? ? enabled : allowed_ids
  end

  def resolve_visible_project_ids(projects, filters:)
    request_filters = filters || {}
    allowed_ids = projects.map { |project| project.id.to_s }
    scoped_id = scoped_project_id(projects, request_filters)
    return [ scoped_id ] if scoped_id.present?

    payload = persisted_project_visibility_payload

    selected = if stored_project_visibility?
      persisted_visible_project_ids(allowed_ids: allowed_ids)
    else
      allowed_ids
    end

    if request_filters[:project_visibility_applied].to_s == "1"
      selected = Array(request_filters[:visible_project_ids]).map(&:to_s).reject(&:blank?) & allowed_ids
      persist_visible_project_ids(selected, available_ids: allowed_ids)
      return selected
    end

    toggle_project_id = request_filters[:toggle_project_id].to_s
    toggle_state = request_filters[:project_visible].to_s
    if toggle_project_id.present? && allowed_ids.include?(toggle_project_id)
      selected = allowed_ids if !stored_project_visibility? && payload[:ids].empty?
      if toggle_state == "1"
        selected |= [ toggle_project_id ]
      else
        selected -= [ toggle_project_id ]
      end
      persist_visible_project_ids(selected, available_ids: allowed_ids)
      return selected
    end

    if stored_project_visibility?
      available_ids = payload[:available_ids]
      selected &= allowed_ids
      if available_ids.present? && (available_ids & allowed_ids).empty?
        selected = allowed_ids
      end

      if payload[:legacy_format] && (selected != payload[:ids] || available_ids != allowed_ids)
        persist_visible_project_ids(selected, available_ids: allowed_ids) if filters
      end

      return selected
    end

    persist_visible_project_ids(selected, available_ids: allowed_ids) if filters
    selected
  end

  def scoped_project_id(projects, filters)
    requested_id = filters[:project_scope_id].to_s.presence
    return nil if requested_id.blank?

    allowed_ids = projects.map { |project| project.id.to_s }
    allowed_ids.include?(requested_id) ? requested_id : nil
  end

  def cross_workspace_task_blockout_events(range_start:, range_end:)
    policy_scope(KalendariumEvent)
      .where.not(workspace_id: @workspace.id)
      .where(created_by_id: current_user.id)
      .joins(:kalendarium_project)
      .where(kalendarium_projects: { slug: Kalendarium::TasksProjectEnsurer::PROJECT_SLUG })
      .includes(:workspace, :kalendarium_calendar, :kalendarium_project, :linked_page)
      .where.not(status: "cancelled")
      .for_range(range_start, range_end)
      .order(:starts_at_utc)
      .to_a
  end

  def event_scope_for_range(range_start, range_end)
    policy_scope(KalendariumEvent)
      .includes(:kalendarium_calendar, :kalendarium_project, :linked_page)
      .where(kalendarium_calendar_id: @visible_event_calendars.map(&:id))
      .where.not(status: "cancelled")
      .where(
        "kalendarium_events.starts_at_utc < ? AND (kalendarium_events.ends_at_utc > ? OR kalendarium_events.rrule IS NOT NULL)",
        range_end,
        range_start
      )
      .order(:starts_at_utc)
  end

  def expand_recurring_events(events, range_start:, range_end:)
    Kalendarium::RecurrenceExpander.new(
      events: events,
      range_start: range_start,
      range_end: range_end,
      time_zone: current_user.time_zone
    ).call
  end

  def calendar_filter_session
    session[:kalendarium_calendar_selection] ||= {}
  end

  def calendar_filter_workspace_key
    @workspace.id.to_s
  end

  def stored_calendar_selection?
    workspace_calendar_preference_present?("calendar_selection") ||
      calendar_filter_session.key?(calendar_filter_workspace_key)
  end

  def persisted_calendar_selection_payload
    raw = workspace_calendar_preference(
      "calendar_selection",
      fallback: calendar_filter_session[calendar_filter_workspace_key]
    )
    if raw.is_a?(Hash)
      mode = (raw["mode"] || raw[:mode]).to_s
      if %w[all none selected all_except].include?(mode)
        ids = Array(raw["ids"] || raw[:ids]).map(&:to_s).reject(&:blank?).uniq
        { mode: mode, ids: ids, available_ids: [], legacy_format: false }
      else
        selected_ids = Array(raw["selected_ids"] || raw[:selected_ids]).map(&:to_s).reject(&:blank?).uniq
        available_ids = Array(raw["available_ids"] || raw[:available_ids]).map(&:to_s).reject(&:blank?).uniq
        { mode: "selected", ids: selected_ids, available_ids: available_ids, legacy_format: true }
      end
    else
      selected_ids = Array(raw).map(&:to_s).reject(&:blank?).uniq
      { mode: "selected", ids: selected_ids, available_ids: [], legacy_format: true }
    end
  end

  def persisted_selected_calendar_ids(allowed_ids:)
    payload = persisted_calendar_selection_payload

    if payload[:legacy_format]
      return payload[:ids] & allowed_ids
    end

    case payload[:mode]
    when "all"
      allowed_ids
    when "none"
      []
    when "all_except"
      allowed_ids - payload[:ids]
    else
      payload[:ids] & allowed_ids
    end
  end

  def stale_or_legacy_empty_selection?(allowed_ids:)
    return false if allowed_ids.blank?

    payload = persisted_calendar_selection_payload
    selected_ids = payload[:ids]
    available_ids = payload[:available_ids]

    if payload[:legacy_format]
      return true if selected_ids.present? && (selected_ids & allowed_ids).empty?
      return false unless selected_ids.empty?
      return false if available_ids.empty?

      return (available_ids & allowed_ids).empty?
    end

    payload[:mode] == "selected" && selected_ids.present? && (selected_ids & allowed_ids).empty?
  end

  def persist_selected_calendar_ids(ids, available_ids: nil)
    payload = compact_visibility_payload(ids, available_ids)
    if persist_workspace_calendar_preference!("calendar_selection", payload)
      clear_session_workspace_preference!(:kalendarium_calendar_selection, calendar_filter_workspace_key)
    else
      calendar_filter_session[calendar_filter_workspace_key] = payload
    end
  end

  def project_visibility_session
    session[:kalendarium_project_visibility] ||= {}
  end

  def project_visibility_workspace_key
    @workspace.id.to_s
  end

  def stored_project_visibility?
    workspace_calendar_preference_present?("project_visibility") ||
      project_visibility_session.key?(project_visibility_workspace_key)
  end

  def persisted_project_visibility_payload
    raw = workspace_calendar_preference(
      "project_visibility",
      fallback: project_visibility_session[project_visibility_workspace_key]
    )
    if raw.is_a?(Hash)
      mode = (raw["mode"] || raw[:mode]).to_s
      if %w[all none selected all_except].include?(mode)
        {
          mode: mode,
          ids: Array(raw["ids"] || raw[:ids]).map(&:to_s).reject(&:blank?).uniq,
          available_ids: [],
          legacy_format: false
        }
      else
        {
          mode: "selected",
          ids: Array(raw["selected_ids"] || raw[:selected_ids]).map(&:to_s).reject(&:blank?).uniq,
          available_ids: Array(raw["available_ids"] || raw[:available_ids]).map(&:to_s).reject(&:blank?).uniq,
          legacy_format: true
        }
      end
    else
      {
        mode: "selected",
        ids: Array(raw).map(&:to_s).reject(&:blank?).uniq,
        available_ids: [],
        legacy_format: true
      }
    end
  end

  def persist_visible_project_ids(ids, available_ids: nil)
    payload = compact_visibility_payload(ids, available_ids)
    if persist_workspace_calendar_preference!("project_visibility", payload)
      clear_session_workspace_preference!(:kalendarium_project_visibility, project_visibility_workspace_key)
    else
      project_visibility_session[project_visibility_workspace_key] = payload
    end
  end

  def persisted_visible_project_ids(allowed_ids:)
    payload = persisted_project_visibility_payload

    case payload[:mode]
    when "all"
      allowed_ids
    when "none"
      []
    when "all_except"
      allowed_ids - payload[:ids]
    else
      payload[:ids] & allowed_ids
    end
  end

  def compact_visibility_payload(ids, available_ids)
    available = Array(available_ids).map(&:to_s).reject(&:blank?).uniq
    selected = Array(ids).map(&:to_s).reject(&:blank?).uniq
    selected &= available if available.any?

    return { "mode" => "none" } if available.any? && selected.empty?
    return { "mode" => "all" } if available.any? && selected.sort == available.sort

    deselected = available - selected
    if available.any? && deselected.any? && deselected.size < selected.size
      { "mode" => "all_except", "ids" => deselected }
    else
      { "mode" => "selected", "ids" => selected }
    end
  end

  def clear_session_workspace_preference!(session_key, workspace_key)
    workspace_preferences = session[session_key]
    return unless workspace_preferences.respond_to?(:delete)

    workspace_preferences.delete(workspace_key)
    session.delete(session_key) if workspace_preferences.empty?
  end
end
