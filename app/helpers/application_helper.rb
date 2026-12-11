module ApplicationHelper
  NOTAE_PWA_LIGHT_THEME_COLOR = "#fcfcfb".freeze
  NOTAE_PWA_DARK_THEME_COLOR = "#171a1d".freeze
  NOTAE_PWA_BACKGROUND_COLOR = "#f5f5f4".freeze

  def emoji_picker_categories
    EmojiCatalog.categories
  end

  def workspace_custom_emojis(workspace)
    return [] if workspace.blank?

    @workspace_custom_emojis ||= {}
    @workspace_custom_emojis[workspace.id] ||= workspace.custom_emojis.ordered.with_attached_image.select { |emoji| safe_workspace_emoji_image?(emoji) }
  end

  def safe_workspace_emoji_image?(emoji)
    emoji&.image&.attached? && Notae::UploadPolicy.safe_inline_image_content_type?(emoji.image.blob.content_type)
  end

  def document_local_timestamp(timestamp)
    return "" if timestamp.blank?

    timestamp.in_time_zone(current_user&.time_zone.presence || Time.zone).strftime("%a %-d %b %Y %H:%M %Z")
  end

  def render_notae_icon(icon_value, workspace:, fallback:, css_class: nil, label: nil)
    resolved_icon = resolved_notae_icon(icon_value, workspace:, fallback:)
    wrapper_classes = [ "notae-icon-renderer", css_class, ("is-custom" if resolved_icon[:kind] == :custom) ].compact.join(" ")
    wrapper_options = { class: wrapper_classes }
    if label.present?
      wrapper_options[:aria] = { label: label }
      wrapper_options[:role] = "img" if resolved_icon[:kind] == :builtin
    end

    content_tag(:span, **wrapper_options) do
      if resolved_icon[:kind] == :custom
        image_tag resolved_icon[:emoji].image, alt: label || resolved_icon[:emoji].display_name, class: "notae-icon-renderer-image"
      elsif resolved_icon[:kind] == :builtin
        notae_icon_svg(resolved_icon[:value], css_class: "notae-icon-renderer-glyph")
      else
        content_tag(:span, resolved_icon[:value], class: "notae-icon-renderer-glyph")
      end
    end
  end

  def ui_workspaces
    return [] unless user_signed_in?

    @ui_workspaces ||= workspace_scope_with_slug
                        .select(:id, :slug, :name, :workspace_color, :analytics_enabled, :updated_at, :created_at)
                        .order(:created_at)
                        .to_a
  end

  def ui_current_workspace
    return nil unless user_signed_in?
    return @workspace if defined?(@workspace) && @workspace&.persisted? && @workspace.slug.present?
    return @ui_current_workspace if defined?(@ui_current_workspace)

    requested_slug = params[:workspace_slug].presence
    @ui_current_workspace =
      if requested_slug
        ui_workspaces.find { |workspace| workspace.slug == requested_slug }
      else
        ui_workspaces.first
      end
  end

  def ui_sidebar_pages_by_parent
    workspace = ui_current_workspace
    return {} unless workspace

    @ui_sidebar_pages_by_parent ||= policy_scope(Page)
                                    .for_workspace(workspace)
                                    .active
                                    .order(:created_at)
                                    .to_a
                                    .group_by(&:parent_page_id)
  end

  def ui_sidebar_databases
    workspace = ui_current_workspace
    return [] unless workspace

    @ui_sidebar_databases ||= policy_scope(Database)
                              .for_workspace(workspace)
                              .active
                              .select(:id, :name, :icon, :updated_at, :created_at)
                              .order(:created_at)
                              .limit(12)
                              .to_a
  end

  def ui_sidebar_recent_pages(limit: 6)
    workspace = ui_current_workspace
    return [] unless workspace

    @ui_sidebar_recent_pages ||= {}
    @ui_sidebar_recent_pages[limit] ||= policy_scope(Page)
                                        .for_workspace(workspace)
                                        .active
                                        .standalone_top_level
                                        .select(:id, :title, :icon, :updated_at)
                                        .order(updated_at: :desc)
                                        .limit(limit)
                                        .to_a
  end

  def ui_sidebar_recent_databases(limit: 6)
    workspace = ui_current_workspace
    return [] unless workspace

    @ui_sidebar_recent_databases ||= {}
    @ui_sidebar_recent_databases[limit] ||= policy_scope(Database)
                                            .for_workspace(workspace)
                                            .active
                                            .left_outer_joins(:linked_page)
                                            .where(pages: { parent_page_id: nil })
                                            .select(:id, :name, :icon, :updated_at)
                                            .order(updated_at: :desc)
                                            .limit(limit)
                                            .to_a
  end

  def ui_sidebar_recent_meetings(limit: 6)
    workspace = ui_current_workspace
    return [] unless workspace

    @ui_sidebar_recent_meetings ||= {}
    @ui_sidebar_recent_meetings[limit] ||= policy_scope(Page)
                                           .for_workspace(workspace)
                                           .active
                                           .top_level
                                           .meeting_notes
                                           .select(:id, :title, :updated_at)
                                           .order(updated_at: :desc)
                                           .limit(limit)
                                           .to_a
  end

  def ui_sidebar_recent_workspaces(limit: 6)
    return [] unless user_signed_in?

    @ui_sidebar_recent_workspaces ||= {}
    @ui_sidebar_recent_workspaces[limit] ||= workspace_scope_with_slug
                                             .select(:id, :slug, :name, :workspace_color, :updated_at)
                                             .order(updated_at: :desc)
                                             .limit(limit)
                                             .to_a
  end

  def render_workspace_color_marker(workspace, css_class: nil)
    return "".html_safe if workspace.blank?

    content_tag(
      :span,
      "",
      class: [ "notae-workspace-color-dot", css_class ].compact.join(" "),
      style: "--notae-workspace-color-swatch: #{workspace.display_color};",
      aria: { hidden: true }
    )
  end

  def current_workspace_color
    return @workspace.display_color if defined?(@workspace) && @workspace.present?

    ui_current_workspace&.display_color
  end

  def analytics_surface_for_request
    return "nota" if controller_name == "pages"
    return "grid" if controller_name.in?(%w[databases db_rows db_cells db_properties database_views database_comments])
    return "ai" if controller_name.in?(%w[ai_assistant ai_conversation_histories knowledge_suggestions agent_actions workflow_runs])
    return "calendar" if controller_name.start_with?("kalendarium")
    return "meetings" if controller_name.in?(%w[meetings meeting_sessions meeting_extension_tokens])
    return "search" if controller_name.in?(%w[searches libraries])
    return "settings" if controller_name.end_with?("settings") || controller_name.in?(%w[preferences account_settings notification_settings subscription_settings])
    return "home" if controller_name.in?(%w[home workspace_home])

    "other"
  end

  def workspace_notification_bar_presenter
    return nil unless user_signed_in?

    workspace = workspace_notification_bar_workspace
    return nil if workspace.blank?

    @workspace_notification_bar_presenters ||= {}
    @workspace_notification_bar_presenters[workspace.id] ||= WorkspaceNotificationBarPresenter.new(
      workspace: workspace,
      user: current_user,
      reference_time: Time.zone.now
    )
  end

  def notae_dom_key(value)
    value.to_s.gsub(/[^a-zA-Z0-9_-]/, "_")
  end

  def same_workspace_turbo_navigation?(workspace_slug = params[:workspace_slug])
    return false unless request.headers["X-Turbo-Request-Id"].present?

    current_slug = workspace_slug.to_s.strip
    return false if current_slug.blank?

    referer_slug = workspace_slug_from_referer
    referer_slug.present? && referer_slug == current_slug
  end

  def ui_sidebar_recent_favorites(limit: 6)
    workspace = ui_current_workspace
    return [] unless workspace

    @ui_sidebar_recent_favorites ||= {}
    @ui_sidebar_recent_favorites[[ workspace.id, limit ]] ||= begin
      policy_scope(Favorite)
        .for_workspace(workspace)
        .for_user(current_user)
        .recent
        .includes(:favoritable)
        .limit(limit * 2)
        .filter_map do |favorite|
          record = favorite.favoritable
          next if record.blank?
          next if record.respond_to?(:archived?) && record.archived?

          type =
            case favorite.favoritable_type
            when "Page"
              :page
            when "Database"
              :database
            end
          next if type.blank?

          { type: type, record: record, updated_at: favorite.created_at }
        end
        .first(limit)
    end
  end

  def workspace_slug_from_referer
    referer = request.referer.to_s
    return "" if referer.blank?

    path = URI.parse(referer).path
    match = path.match(%r{\A/w/([^/?#]+)})
    match ? Rack::Utils.unescape(match[1].to_s) : ""
  rescue URI::InvalidURIError
    ""
  end

  def notae_sidebar_link_classes(path = nil, active: false)
    is_active = active || (path.present? && current_page?(path))
    base = "notae-sidebar-link"
    is_active ? "#{base} active" : base
  end

  def notae_shell_link_data(action: "click->shell#close")
    {
      action: action,
      turbo_prefetch: false
    }
  end

  def linked_document_label(record)
    case record
    when Database
      record.name
    when Page
      record.linked_database&.name.presence || record.title
    else
      record.to_s
    end
  end

  def linked_document_icon(record)
    case record
    when Database
      record.icon.presence || record.linked_page&.icon.presence || :grid
    when Page
      database = record.linked_database
      database&.icon.presence || record.icon.presence || (database.present? ? :grid : :nota)
    else
      :nota
    end
  end

  def linked_document_path(record, workspace:, embedded: false)
    case record
    when Database
      params = { workspace_slug: workspace.slug, id: record.id }
      params[:embedded] = "1" if embedded
      database_path(params)
    when Page
      if record.linked_database.present?
        linked_document_path(record.linked_database, workspace:, embedded:)
      else
        params = { workspace_slug: workspace.slug, id: record.id }
        params[:embedded] = "1" if embedded
        page_path(params)
      end
    end
  end

  def notae_pwa_light_theme_color
    NOTAE_PWA_LIGHT_THEME_COLOR
  end

  def notae_pwa_dark_theme_color
    NOTAE_PWA_DARK_THEME_COLOR
  end

  def notae_pwa_background_color
    NOTAE_PWA_BACKGROUND_COLOR
  end

  def notae_auth_brand_icon_path
    case notae_theme_body_class
    when "notae-theme-dark"
      "/icon-dark-v5.svg"
    else
      "/icon-light-v5.svg"
    end
  end

  def notae_web_push_public_key
    WebPush::Configuration.public_key.to_s
  end

  def page_cover_asset_path(cover_preset_key)
    definition = Page.cover_preset_definition(cover_preset_key)
    return nil unless definition&.fetch(:kind, nil) == :asset

    "page_covers/#{definition.fetch(:key)}.svg"
  end

  def page_cover_picker_groups(workspace: nil, user: current_user)
    groups = Page::COVER_PRESET_GROUPS.dup
    recent_assets = workspace_recent_cover_assets(workspace, user)
    return groups if recent_assets.empty?

    groups + [ { key: "recent", label: "Recent", presets: recent_assets, kind: :recent } ]
  end

  def page_cover_preset_group_index(cover_preset_key)
    Page.cover_preset_group_index(cover_preset_key)
  end

  def page_cover_preset_style(cover_preset_key, focal_y: 50)
    definition = Page.cover_preset_definition(cover_preset_key)
    return nil if definition.blank?

    style_parts = [
      "background-size: cover",
      "background-repeat: no-repeat",
      "background-position: center #{focal_y.to_i.clamp(0, 100)}%"
    ]

    case definition.fetch(:kind)
    when :asset
      asset_path_value = page_cover_asset_path(cover_preset_key)
      return nil if asset_path_value.blank?

      style_parts.unshift("background-image: url('#{asset_path(asset_path_value)}')")
    when :style
      style_parts.unshift("background: #{definition.fetch(:background)}")
      style_parts[-1] = "background-position: center"
    else
      return nil
    end

    style_parts.join("; ")
  end

  def workspace_recent_cover_assets(workspace, user)
    return [] if workspace.blank? || user.blank?

    @workspace_recent_cover_assets ||= {}
    @workspace_recent_cover_assets[[ workspace.id, user.id ]] ||=
      workspace.cover_assets.for_picker(workspace, user).with_attached_image.limit(12).to_a
  end

  def cover_display_image(record, preview: false)
    return nil if record.blank?

    if record.cover_image.attached?
      record.cover_image
    elsif preview
      record.cover_remote_thumb_url.presence || record.cover_remote_url.presence
    else
      record.cover_remote_url.presence
    end
  end

  def cover_attribution(record)
    return nil if record.blank?
    return nil if record.cover_artist_name.blank? || record.cover_artist_url.blank? || record.cover_source_url.blank?

    {
      artist_name: record.cover_artist_name,
      artist_url: record.cover_artist_url,
      source_name: record.cover_source_name.presence || WorkspaceCoverAsset::DEFAULT_SOURCE_NAME,
      source_url: record.cover_source_url
    }
  end

  def cover_asset_attribution(asset)
    return nil if asset.blank?
    return nil if asset.artist_name.blank? || asset.artist_url.blank? || asset.source_url.blank?

    {
      artist_name: asset.artist_name,
      artist_url: asset.artist_url,
      source_name: asset.display_source_name,
      source_url: asset.source_url
    }
  end

  def cover_asset_selected?(asset, record)
    return false if asset.blank? || record.blank?

    if asset.remote?
      record.cover_remote_url.present? && record.cover_remote_url == asset.remote_image_url
    elsif asset.image.attached? && record.cover_image.attached?
      asset.image.blob_id == record.cover_image.blob_id
    else
      false
    end
  end

  def notae_glass_menu_attributes(deferred: false)
    tag.attributes(data: {
      controller: ("liquid-glass" unless deferred),
      liquid_glass_kind_value: "surface",
      notae_glass_surface: "menu"
    })
  end

  def notae_theme_body_class
    return "notae-theme-light" unless user_signed_in?

    case current_user.theme_preference
    when "dark"
      "notae-theme-dark"
    when "system"
      "notae-theme-system"
    else
      "notae-theme-light"
    end
  end

  def format_date_mention(date:, preference:)
    DateMentions::Formatter.format(date: date, preference: preference)
  end

  def knowledge_suggestion_task_database_options(databases)
    Array(databases).map do |database|
      icon = if Page.custom_emoji_token?(database.icon)
        "🗃️"
      else
        database.icon.presence || "🗃️"
      end
      [ "#{icon} #{database.name}", database.id ]
    end
  end

  def ai_safe_sources(sources)
    Array(sources).filter_map do |source|
      normalized = source.respond_to?(:with_indifferent_access) ? source.with_indifferent_access : source
      safe_url = ai_safe_source_url(normalized[:url])
      next if safe_url.blank?

      normalized.merge(url: safe_url)
    end
  end

  def ai_safe_source_url(raw_url)
    value = raw_url.to_s.strip
    return nil if value.blank?

    if value.start_with?("/")
      return nil if value.start_with?("//")

      parsed = URI.parse(value)
      return nil if parsed.scheme.present? || parsed.host.present?

      return value
    end

    parsed = URI.parse(value)
    return nil unless %w[http https].include?(parsed.scheme)
    return nil if parsed.host.blank?

    value
  rescue URI::InvalidURIError
    nil
  end

  def ai_agent_update_preview(update, line_limit: 6)
    Array(update[:preview].to_s.split(/\r?\n/))
      .map(&:strip)
      .reject(&:blank?)
      .first(line_limit)
      .join("\n")
  end

  def ai_agent_update_time(update)
    value = update[:updated_at]
    return value if value.respond_to?(:to_time)

    Time.iso8601(update[:updated_at_iso8601].to_s)
  rescue ArgumentError, TypeError
    nil
  end

  def ai_rail_timeline_entries(conversations:, updates:)
    sequence = 0

    entries = Array(conversations).map do |conversation|
      entry = {
        kind: :conversation,
        timestamp: conversation.created_at,
        sequence: sequence,
        conversation: conversation
      }
      sequence += 1
      entry
    end

    entries.concat(
      Array(updates).map do |update|
        entry = {
          kind: :update,
          timestamp: ai_agent_update_time(update),
          sequence: sequence,
          update: update
        }
        sequence += 1
        entry
      end
    )

    entries.sort_by { |entry| [ entry[:timestamp] || Time.at(0), entry[:sequence] ] }
  end

  def ai_external_source_url?(url)
    ai_safe_source_url(url).to_s.match?(%r{\Ahttps?://}i)
  end

  private

  def resolved_notae_icon(icon_value, workspace:, fallback:)
    return { kind: :builtin, value: icon_value } if icon_value.is_a?(Symbol)

    value = icon_value.to_s.strip.presence
    if value.blank?
      builtin = { "📄" => :nota, "🗃️" => :grid, "🗓️" => :kalendarium }[fallback]
      return { kind: :builtin, value: builtin } if builtin

      return { kind: :unicode, value: fallback }
    end

    if workspace.present? && Page.custom_emoji_token?(value)
      custom_emoji_id = Page.custom_emoji_id_from_token(value)
      custom_emoji = workspace_custom_emojis(workspace).find { |emoji| emoji.id.to_s == custom_emoji_id.to_s }
      return { kind: :custom, emoji: custom_emoji } if custom_emoji&.image&.attached?
    end

    { kind: :unicode, value: value }
  end

  def workspace_scope_with_slug
    policy_scope(Workspace).where.not(slug: [ nil, "" ])
  end

  def workspace_notification_bar_workspace
    if defined?(@workspace) && @workspace.present?
      return @workspace if @workspace.respond_to?(:persisted?) && @workspace.persisted? && @workspace.slug.present?
    end
    return nil if params[:workspace_slug].blank?

    ui_current_workspace
  end
end
