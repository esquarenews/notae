require "rails_helper"

RSpec.describe "Pages", type: :request do
  it "styles the active tab with stronger emphasis" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include(".notae-page-tab-shell.is-active {\n  border-color: color-mix(in srgb, var(--notae-tab-accent) 56%, var(--notae-border));\n  background: color-mix(in srgb, var(--notae-tab-accent) 22%, var(--notae-surface-raised));\n  box-shadow: 0 8px 18px color-mix(in srgb, var(--notae-tab-accent) 18%, rgba(15, 23, 42, 0.18)), inset 0 1px 0 rgba(255, 255, 255, 0.42);\n  transform: translateY(-1px);")
  end

  it "pins the new tab action to the right edge of the tab strip" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include(".notae-page-tabs {\n  display: flex;\n  align-items: flex-start;\n  gap: 0.72rem;")
    expect(stylesheet).to include(".notae-page-tabs-list {\n  display: flex;\n  align-items: center;\n  flex: 1 1 auto;\n  min-width: 0;")
    expect(stylesheet).to include(".notae-page-tab-create-form {\n  margin: 0 0 0 auto;\n  flex: 0 0 auto;")
    expect(stylesheet).to include(".notae-page-tab-shell {\n  --notae-tab-accent: #94a3b8;\n  position: relative;")
    expect(stylesheet).to include("  padding: 0.14rem 0.18rem 0.14rem 0.56rem;")
    expect(stylesheet).to include(".notae-page-tab {\n  display: inline-flex;")
    expect(stylesheet).to include("  padding: 0.24rem 0.18rem 0.24rem 0.16rem;")
  end

  it "renders the shared topbar as a translucent blurred surface" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include("--notae-glass-amount: calc(var(--notae-glass-preview, var(--notae-glass-intensity, 55)) / 100);")
    expect(stylesheet).to include(".notae-shell {\n  --notae-topbar-overlay-depth: 4.15rem;")
    expect(stylesheet).to include("  --notae-topbar-content-clearance: calc(var(--notae-topbar-overlay-depth) + 0.35rem);")
    expect(stylesheet).to include(".notae-topbar {\n  min-height: 4rem;")
    expect(stylesheet).to include("  position: sticky;\n  top: 0.9rem;\n  z-index: 240;\n  isolation: isolate;")
    expect(stylesheet).to include("  border: 1px solid var(--notae-glass-border);")
    expect(stylesheet).to include("  background: var(--notae-glass-shine), var(--notae-glass-surface);")
    expect(stylesheet).to include("  -webkit-backdrop-filter: var(--notae-glass-filter);")
    expect(stylesheet).to include("  backdrop-filter: var(--notae-glass-filter);")
    expect(stylesheet).not_to include("body.notae-theme-dark .notae-topbar,")
    expect(stylesheet).not_to include("body.notae-theme-system .notae-topbar,")
    expect(stylesheet).to include(".notae-sidebar,\n.notae-ai-rail,\n.notae-mobile-tabbar {\n  background: var(--notae-surface);\n}")
    expect(stylesheet).to include(".notae-content {\n  padding: var(--notae-topbar-content-clearance) clamp(1.1rem, 3vw, 2.8rem) 2.4rem;\n}")
    expect(stylesheet).to include(".notae-content.notae-content-page {\n  max-width: none;\n  margin: 0;\n  padding: var(--notae-topbar-content-clearance) 0 1.9rem;\n}")
    expect(stylesheet).to include(".notae-content.notae-content-home {\n  max-width: none;\n  margin: 0;\n  padding: var(--notae-topbar-content-clearance) 0 1.9rem;\n}")
    expect(stylesheet).to include(".notae-content.notae-content-overlay-page {\n  padding-top: 0;\n}")
    expect(stylesheet).to include(".notae-content.notae-content-wide {\n  max-width: none;\n  width: 100%;\n  margin: 0;\n  padding: var(--notae-topbar-content-clearance) clamp(0.6rem, 1.6vw, 1rem) 1.8rem;\n}")
    expect(stylesheet).to include(".notae-content.notae-content-kalendarium {\n  padding: var(--notae-topbar-content-clearance) clamp(0.6rem, 1.4vw, 1rem) 1.8rem;\n}")
    expect(stylesheet).to include(".notae-page-cover {\n  padding-top: 0.4rem;\n}")
    expect(stylesheet).to include(".notae-page-cover-frame {\n  margin: 0 clamp(0.9rem, 3vw, 1.4rem);\n  height: clamp(230px, 31vw, 360px);")
  end

  it "keeps document pages without covers below the topbar" do
    owner = User.create!(email: "page-standard-surface-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Standard pages", slug: "standard-pages")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Standard page")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:ok)

    document = Nokogiri::HTML(response.body)
    content = document.at_css("main.notae-content")

    expect(content&.[]("class")).to include("notae-content-page")
    expect(content&.[]("class")).not_to include("notae-content-overlay-page")
  end

  it "keeps covered document pages in the topbar overlap mode" do
    owner = User.create!(email: "page-cover-surface-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Covered pages", slug: "covered-pages")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(
      workspace: workspace,
      created_by: owner,
      title: "Covered page",
      cover_preset_key: Page::COVER_PRESET_KEYS.first,
      cover_focal_y: 45
    )
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:ok)

    document = Nokogiri::HTML(response.body)
    content = document.at_css("main.notae-content")

    expect(content&.[]("class")).to include("notae-content-page")
    expect(content&.[]("class")).to include("notae-content-overlay-page")
  end

  it "keeps the title save status above the cover controls without lifting the closed picker" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include(".notae-page-title-form {\n  width: 100%;\n  position: relative;\n  z-index: 80;")
    expect(stylesheet).to include(".notae-page-title-form .notae-doc-muted {\n  position: relative;\n  z-index: 81;")
    expect(stylesheet).to include(".notae-page-cover-controls {\n  position: absolute;")
    expect(stylesheet).to include("  z-index: 32;")
    expect(stylesheet).to include(".notae-page-cover-controls:has(.notae-cover-picker[open]) {\n  z-index: var(--notae-layer-popover-region);\n}")
  end

  it "keeps the green flash notice above page controls and popovers" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include("--notae-layer-flash: 1400;")
    expect(stylesheet).to include(".notae-content > #notae_flash_messages {\n  position: fixed;\n  top: var(--notae-topbar-content-clearance);\n  left: 0;\n  right: 0;\n  z-index: var(--notae-layer-flash);")
  end

  it "elevates shared context menu layers above page chrome while staying below flash" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include("--notae-layer-popover-region: 1080;")
    expect(stylesheet).to include("--notae-layer-popover-parent: 1100;")
    expect(stylesheet).to include("--notae-layer-popover: 1120;")
    expect(stylesheet).to include("--notae-layer-popover-floating: 1160;")
    expect(stylesheet).to include("--notae-layer-modal: 1200;")
    expect(stylesheet).to include("--notae-layer-flash: 1400;")
  end

  it "lifts open page and grid header tool menus above the title layer" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include(".notae-page-header-tools:has(.notae-page-header-action[open]),\n.notae-page-header-tools:has(.notae-cover-picker[open]),\n.notae-page-header-tools:has(.notae-comments-menu[open]),\n.notae-db-header-tools:has(.notae-page-header-action[open]),\n.notae-db-header-tools:has(.notae-cover-picker[open]),\n.notae-db-header-tools:has(.notae-comments-menu[open]) {\n  position: relative;\n  z-index: var(--notae-layer-popover-parent);\n  isolation: isolate;\n}")
  end

  it "pushes overlapping title icons high into the cover area" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include(".notae-page-icon-display.is-over-cover {\n  margin-top: calc(-1.18 * var(--notae-title-icon-size));")
    expect(stylesheet).to include("@media (max-width: 760px) {\n  .notae-emoji-picker-section .notae-page-emoji-grid {\n    grid-template-columns: repeat(6, minmax(0, 1fr));\n  }\n\n  .notae-page-icon-display.is-over-cover {\n    margin-top: calc(-1 * var(--notae-title-icon-size));")
  end

  it "styles quote blocks as larger serif pull quotes with a left rule" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include(".notae-doc-editor.is-blockquote .ProseMirror {\n  margin: 0 0.85rem 0 0.65rem;\n  padding: 0.14rem 0 0.14rem 0.95rem;\n  border-left: 3px solid color-mix(in srgb, #78716c 58%, #d6d3d1);\n  color: rgba(68, 64, 60, 0.7);\n  font-family: Georgia, \"Times New Roman\", serif;\n  font-size: 1.3em;\n  font-style: italic;")
    expect(stylesheet).to include(".notae-doc-editor.is-blockquote .ProseMirror blockquote {\n  margin: 0;\n}")
  end

  it "styles heading 4 as a distinct smaller heading with muted emphasis" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include(".notae-doc-editor.is-heading-4 .ProseMirror {\n  font-size: 1.08rem;\n  font-weight: 700;\n  color: rgba(68, 64, 60, 0.8);\n}")
  end

  it "renders static block content first and keeps editor JSON local for lazy hydration" do
    owner = User.create!(email: "pages-lazy-editor-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Lazy editor page", slug: "lazy-editor-page")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Lazy editor")
    block = Block.create!(
      workspace: workspace,
      page: page,
      created_by: owner,
      block_type: "paragraph",
      content_json: {
        "type" => "doc",
        "content" => [
          {
            "type" => "paragraph",
            "content" => [ { "type" => "text", "text" => "Static opening text" } ]
          }
        ]
      }
    )
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:ok)
    expect(response.headers["X-Notae-Perf-Action"]).to eq("PagesController#show")
    document = Nokogiri::HTML(response.body)
    editor = document.at_css(%([data-block-editor-block-id-value="#{block.id}"]))
    static_content = document.at_css("#block_#{block.id} .notae-doc-static-content")

    expect(editor).to be_present
    expect(editor["data-block-editor-content-url-value"]).to eq(content_page_block_path(workspace_slug: workspace.slug, page_id: page.id, id: block.id))
    expect(JSON.parse(editor["data-block-editor-initial-json-value"])).to eq(block.content_json)
    expect(static_content&.text).to include("Static opening text")
    expect(editor["data-block-editor-touch-text-entry-value"]).to eq("false")
  end

  it "marks empty paragraph blocks for touch text-entry preparation" do
    owner = User.create!(email: "pages-touch-text-entry-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Touch text entry", slug: "touch-text-entry")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Touch text entry page")
    block = Block.create!(workspace: workspace, page: page, created_by: owner, block_type: "paragraph")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    editor = document.at_css(%([data-block-editor-block-id-value="#{block.id}"]))

    expect(editor).to be_present
    expect(editor["data-block-editor-touch-text-entry-value"]).to eq("true")
  end

  it "restores the collapsed ai rail before turbo swaps the next shell into place" do
    application_js = Rails.root.join("app/javascript/application.js").read

    expect(application_js).to include('const AI_RAIL_COLLAPSED_CLASS = "is-ai-rail-collapsed"')
    expect(application_js).to include('syncAiRailCollapsedState(document)')
    expect(application_js).to include('document.addEventListener("turbo:before-render", (event) => {')
    expect(application_js).to include("syncAiRailCollapsedState(newBody)")
  end

  it "creates child tabs without surfacing them as standalone sidebar items" do
    owner = User.create!(email: "pages-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Knowledge", slug: "knowledge")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    parent = Page.create!(workspace: workspace, created_by: owner, title: "Parent Page")
    sign_in owner

    post pages_path(workspace_slug: workspace.slug), params: { page: { title: "Child Page", parent_page_id: parent.id } }

    expect(response).to have_http_status(:redirect)
    get workspace_path(workspace.slug)
    expect(response.body).to include("Parent Page")
    expect(response.body).not_to include("Child Page")
  end

  it "offers editable target workspaces in the page options move form" do
    owner = User.create!(email: "page-move-options-owner@example.com", password: "password123")
    source = Workspace.create!(name: "Source move pages", slug: "source-move-pages")
    target = Workspace.create!(name: "Target move pages", slug: "target-move-pages")
    read_only = Workspace.create!(name: "Read only move pages", slug: "read-only-move-pages")
    Membership.create!(workspace: source, user: owner, role: :owner)
    Membership.create!(workspace: target, user: owner, role: :member)
    Membership.create!(workspace: read_only, user: owner, role: :auditor)
    page = Page.create!(workspace: source, created_by: owner, title: "Moveable nota")
    sign_in owner

    get panel_page_path(workspace_slug: source.slug, id: page.id, panel: "options")

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Move")
    expect(response.body).to include(target.name)
    expect(response.body).not_to include(read_only.name)
    expect(response.body).to include(move_workspace_page_path(workspace_slug: source.slug, id: page.id))
  end

  it "moves a nota and its direct content to another workspace" do
    owner = User.create!(email: "page-move-owner@example.com", password: "password123")
    source = Workspace.create!(name: "Source moved nota", slug: "source-moved-nota")
    target = Workspace.create!(name: "Target moved nota", slug: "target-moved-nota")
    Membership.create!(workspace: source, user: owner, role: :owner)
    Membership.create!(workspace: target, user: owner, role: :owner)
    page = Page.create!(workspace: source, created_by: owner, title: "Move this nota")
    child = Page.create!(workspace: source, created_by: owner, parent_page: page, title: "Child tab")
    block = Block.create!(workspace: source, page: child, created_by: owner, block_type: "paragraph")
    comment = Comment.create!(workspace: source, commentable: block, author: owner, body: "Move this comment")
    share_link = ShareLink.create!(workspace: source, page: page, created_by: owner)
    favorite = Favorite.create!(workspace: source, user: owner, favoritable: page)
    page_template = PageTemplate.create!(
      workspace: source,
      page: page,
      created_by: owner,
      name: "Moved nota template",
      snapshot_json: { "title" => page.title }
    )
    sign_in owner

    patch move_workspace_page_path(workspace_slug: source.slug, id: page.id),
          params: { target_workspace_id: target.id }

    expect(response).to redirect_to(page_path(workspace_slug: target.slug, id: page.id))
    expect(page.reload.workspace).to eq(target)
    expect(child.reload.workspace).to eq(target)
    expect(child.parent_page_id).to eq(page.id)
    expect(block.reload.workspace).to eq(target)
    expect(comment.reload.workspace).to eq(target)
    expect(share_link.reload.workspace).to eq(target)
    expect(favorite.reload.workspace).to eq(target)
    expect(page_template.reload.workspace).to eq(target)
    expect(AuditEvent.where(workspace: target, auditable: page, action: "move")).to exist
  end

  it "does not move hidden descendant tabs into another workspace" do
    owner = User.create!(email: "page-move-hidden-owner@example.com", password: "password123")
    member = User.create!(email: "page-move-hidden-member@example.com", password: "password123")
    source = Workspace.create!(name: "Source hidden moved nota", slug: "source-hidden-moved-nota")
    target = Workspace.create!(name: "Target hidden moved nota", slug: "target-hidden-moved-nota")
    Membership.create!(workspace: source, user: owner, role: :owner)
    Membership.create!(workspace: source, user: member, role: :member)
    Membership.create!(workspace: target, user: member, role: :member)
    page = Page.create!(workspace: source, created_by: owner, title: "Shared parent")
    hidden_child = Page.create!(
      workspace: source,
      created_by: owner,
      parent_page: page,
      title: "Private child",
      permission_mode: :private_page
    )
    hidden_block = Block.create!(workspace: source, page: hidden_child, created_by: owner, block_type: "paragraph")
    sign_in member

    expect do
      patch move_workspace_page_path(workspace_slug: source.slug, id: page.id),
            params: { target_workspace_id: target.id }
    end.not_to change { [ page.reload.workspace_id, hidden_child.reload.workspace_id, hidden_block.reload.workspace_id ] }

    expect(response).to redirect_to(page_path(workspace_slug: source.slug, id: page.id))
    expect(flash[:alert]).to eq("Cannot move documents you do not have access to.")
    expect(AuditEvent.where(workspace: target, auditable: page, action: "move")).not_to exist
  end

  it "shows a default tab for a top-level page before any child tabs exist" do
    owner = User.create!(email: "pages-default-tab-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Default tabs", slug: "default-tabs")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Original note")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    labels = html.css(".notae-page-tabs .notae-page-tab-label").map(&:text).map(&:strip)
    active_link = html.at_css(%(.notae-page-tab.is-active[href="#{page_path(workspace_slug: workspace.slug, id: page.id)}"]))

    expect(labels).to eq([ "Tab 1" ])
    expect(active_link).to be_present
    expect(html.at_css(".notae-page-tab-create-form input[name='page[parent_page_id]']")["value"]).to eq(page.id)
  end

  it "renames the first nota tab without changing the document title" do
    owner = User.create!(email: "pages-root-tab-rename-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Root tab rename", slug: "root-tab-rename")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Client brief")
    sign_in owner

    patch page_path(workspace_slug: workspace.slug, id: page.id),
          params: {
            return_to: page_path(workspace_slug: workspace.slug, id: page.id),
            page: { root_tab_title: "Overview" }
          }

    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: page.id))
    expect(page.reload.title).to eq("Client brief")
    expect(page.root_tab_title).to eq("Overview")

    get page_path(workspace_slug: workspace.slug, id: page.id)

    html = Nokogiri::HTML(response.body)
    expect(html.css(".notae-page-tab-label").map(&:text).map(&:strip)).to eq([ "Overview" ])
    expect(html.at_css(".notae-page-title-input")&.text&.strip).to eq("Client brief")
  end

  it "renders top-of-page tabs under the parent title for sibling notes and linked grids" do
    owner = User.create!(email: "pages-tabs-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Page tabs", slug: "page-tabs")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    group_page = Page.create!(workspace: workspace, created_by: owner, title: "Project")
    note_tab = Page.create!(workspace: workspace, parent_page: group_page, created_by: owner, title: "Research")
    grid_tab_page = Page.create!(workspace: workspace, parent_page: group_page, created_by: owner, title: "Tasks anchor")
    grid_tab = Database.create!(workspace: workspace, created_by: owner, name: "Sprint Grid", linked_page: grid_tab_page)
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: note_tab.id)

    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    labels = html.css(".notae-page-tabs .notae-page-tab-label").map(&:text).map(&:strip)
    title_input = html.at_css(".notae-page-title-input")

    expect(labels).to eq([ "Tab 1", note_tab.title, grid_tab_page.title ])
    expect(html.css(".notae-page-tab-icon")).to be_empty
    expect(title_input["aria-label"]).to eq("Page title")
    expect(title_input.text.strip).to eq(group_page.title)
    expect(html.at_css(%(.notae-page-tab[href="#{page_path(workspace_slug: workspace.slug, id: group_page.id)}"]))).to be_present
    expect(html.at_css(%(.notae-page-tab[href="#{page_path(workspace_slug: workspace.slug, id: note_tab.id)}"]))).to be_present
    expect(html.at_css(%(.notae-page-tab[href="#{database_path(workspace_slug: workspace.slug, id: grid_tab.id)}"]))).to be_present
    expect(html.at_css(".notae-page-tab-create-form input[name='page[parent_page_id]']")["value"]).to eq(group_page.id)
  end

  it "keeps the parent shell visible while switching context into a child tab" do
    owner = User.create!(email: "pages-shell-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Shell tabs", slug: "shell-tabs")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    group_page = Page.create!(
      workspace: workspace,
      created_by: owner,
      title: "Main document",
      icon: "🌿",
      cover_preset_key: Page::COVER_PRESET_KEYS.first
    )
    child_tab = Page.create!(workspace: workspace, parent_page: group_page, created_by: owner, title: "Draft tab")
    sibling_tab = Page.create!(workspace: workspace, parent_page: group_page, created_by: owner, title: "Second tab")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: child_tab.id)

    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    shell_titles = html.css(".notae-page-title-input").map(&:text).map(&:strip)
    tab_shells = html.css(".notae-page-tab-shell")
    tab_labels = html.css(".notae-page-tab-label").map(&:text).map(&:strip)

    expect(shell_titles).to include(group_page.title)
    expect(html.at_css(".notae-page-icon-display")&.text&.strip).to eq(group_page.icon)
    expect(html.at_css(".notae-page-cover-preset")).to be_present
    expect(tab_labels).to eq([ "Tab 1", child_tab.title, sibling_tab.title ])
    expect(tab_shells).not_to be_empty
    expect(tab_shells.all? { |node| node.at_css(".notae-page-tab-menu-trigger").present? }).to be(true)
    expect(html.at_css(%(.notae-page-tab.is-active[href="#{page_path(workspace_slug: workspace.slug, id: child_tab.id)}"]))).to be_present
  end

  it "redirects a new tab into the child context while preserving the parent shell" do
    owner = User.create!(email: "pages-new-tab-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "New child tab", slug: "new-child-tab")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    group_page = Page.create!(
      workspace: workspace,
      created_by: owner,
      title: "Parent shell",
      icon: "🧠",
      cover_preset_key: Page::COVER_PRESET_KEYS.first
    )
    sign_in owner

    post pages_path(workspace_slug: workspace.slug),
         params: { page: { title: "New tab", parent_page_id: group_page.id } }

    created_tab = workspace.pages.find_by!(parent_page: group_page, title: "New tab")
    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: created_tab.id))
    expect(created_tab.icon).to eq(group_page.icon)
    expect(created_tab.cover_preset_key).to eq(group_page.cover_preset_key)

    get page_path(workspace_slug: workspace.slug, id: created_tab.id)

    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    expect(html.at_css(".notae-page-title-input")&.text&.strip).to eq(group_page.title)
    expect(html.at_css(".notae-page-icon-display")&.text&.strip).to eq(group_page.icon)
    expect(html.at_css(".notae-page-cover-preset")).to be_present
    expect(html.at_css(%(.notae-page-tab.is-active[href="#{page_path(workspace_slug: workspace.slug, id: created_tab.id)}"]))).to be_present
  end

  it "inherits an uploaded cover image and icon for a new child tab" do
    owner = User.create!(email: "pages-new-tab-upload-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "New child tab upload", slug: "new-child-tab-upload")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    group_page = Page.create!(
      workspace: workspace,
      created_by: owner,
      title: "Parent shell",
      icon: "🌅"
    )

    Tempfile.create([ "tab-parent-cover", ".png" ]) do |file|
      file.write("fake-png-content")
      file.rewind
      group_page.cover_image.attach(io: file, filename: "parent-cover.png", content_type: "image/png")
    end

    sign_in owner

    post pages_path(workspace_slug: workspace.slug),
         params: { page: { title: "New tab", parent_page_id: group_page.id } }

    created_tab = workspace.pages.find_by!(parent_page: group_page, title: "New tab")

    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: created_tab.id))
    expect(created_tab.icon).to eq(group_page.icon)
    expect(created_tab.cover_image).to be_attached
    expect(created_tab.cover_image.blob_id).to eq(group_page.cover_image.blob_id)
  end

  it "marks the current child page tab as active" do
    owner = User.create!(email: "pages-active-tab-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Active tabs", slug: "active-tabs")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    group_page = Page.create!(workspace: workspace, created_by: owner, title: "Product")
    active_tab = Page.create!(workspace: workspace, parent_page: group_page, created_by: owner, title: "Specs")
    Page.create!(workspace: workspace, parent_page: group_page, created_by: owner, title: "Notes")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: active_tab.id)

    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    active_link = html.at_css(".notae-page-tabs .notae-page-tab.is-active .notae-page-tab-label")

    expect(active_link).to be_present
    expect(active_link.text.strip).to eq(active_tab.title)
    expect(html.at_css(".notae-page-tab-create-form input[name='page[parent_page_id]']")["value"]).to eq(group_page.id)
  end

  it "renames and recolors a tab without leaving the current page" do
    owner = User.create!(email: "pages-rename-tab-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Rename tabs", slug: "rename-tabs")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    group_page = Page.create!(workspace: workspace, created_by: owner, title: "Project Alpha")
    target_tab = Page.create!(workspace: workspace, parent_page: group_page, created_by: owner, title: "Draft")
    current_tab = Page.create!(workspace: workspace, parent_page: group_page, created_by: owner, title: "Current")
    sign_in owner

    patch page_path(workspace_slug: workspace.slug, id: target_tab.id),
          params: {
            return_to: page_path(workspace_slug: workspace.slug, id: current_tab.id),
            page: { title: "Released", tab_color: "purple" }
          }

    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: current_tab.id))
    expect(target_tab.reload.title).to eq("Released")
    expect(target_tab.tab_color).to eq("purple")
    expect(target_tab.parent_page_id).to eq(group_page.id)
  end

  it "shows markdown and pdf exports without the zip action in the options menu" do
    owner = User.create!(email: "pages-export-menu-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Export menu", slug: "export-menu")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Export menu page")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id, options_menu: "open")

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("data-lazy-panel-url-value")
    expect(response.body).to include("panels/options")
    expect(response.body).not_to include("Build ZIP")

    get panel_page_path(workspace_slug: workspace.slug, id: page.id, panel: "options")

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Markdown")
    expect(response.body).to include("PDF")
    expect(response.body).not_to include("Build ZIP")
  end

  it "archives a tab and clears any linked grid association" do
    owner = User.create!(email: "pages-delete-tab-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Delete tabs", slug: "delete-tabs")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    group_page = Page.create!(workspace: workspace, created_by: owner, title: "Ops")
    tab_page = Page.create!(workspace: workspace, parent_page: group_page, created_by: owner, title: "Tracker")
    database = Database.create!(workspace: workspace, created_by: owner, name: "Tracker grid", linked_page: tab_page)
    sign_in owner

    patch remove_tab_page_path(workspace_slug: workspace.slug, id: tab_page.id),
          params: { return_to: page_path(workspace_slug: workspace.slug, id: group_page.id) }

    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: group_page.id))
    expect(tab_page.reload).to be_archived
    expect(database.reload.linked_page).to be_nil
  end

  it "returns to the surviving parent grid after deleting an active child grid tab" do
    owner = User.create!(email: "pages-delete-grid-tab-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Delete grid tab fallback", slug: "delete-grid-tab-fallback")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    parent_database = Database.create!(workspace: workspace, created_by: owner, name: "Tasks")
    Databases::EnsureLinkedPageService.call(database: parent_database, actor: owner)
    child_tab_page = Page.create!(
      workspace: workspace,
      parent_page: parent_database.linked_page,
      created_by: owner,
      title: "Later sprint"
    )
    child_database = Database.create!(
      workspace: workspace,
      created_by: owner,
      name: "Later sprint grid",
      linked_page: child_tab_page
    )
    sign_in owner

    patch remove_tab_page_path(workspace_slug: workspace.slug, id: child_tab_page.id),
          params: { return_to: database_path(workspace_slug: workspace.slug, id: child_database.id) }

    expect(response).to redirect_to(database_path(workspace_slug: workspace.slug, id: parent_database.id))
    expect(child_tab_page.reload).to be_archived
    expect(child_database.reload.linked_page).to be_nil
  end

  it "hides archived pages from workspace sidebar" do
    owner = User.create!(email: "pages-archive-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Private", slug: "private")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Archive me")
    sign_in owner

    patch archive_page_path(workspace_slug: workspace.slug, id: page.id)
    get workspace_path(workspace.slug)

    expect(response.body).not_to include("Archive me")
  end

  it "supports page-level permission overrides: private, workspace, specific users" do
    owner = User.create!(email: "page-perms-owner@example.com", password: "password123")
    member = User.create!(email: "page-perms-member@example.com", password: "password123")
    outsider = User.create!(email: "page-perms-outsider@example.com", password: "password123")
    workspace = Workspace.create!(name: "Perms", slug: "perms")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    Membership.create!(workspace: workspace, user: member, role: :member)
    Membership.create!(workspace: workspace, user: outsider, role: :member)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Visibility Doc")

    sign_in owner
    patch permissions_page_path(workspace_slug: workspace.slug, id: page.id),
          params: { page: { permission_mode: "private_page" } }
    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: page.id))
    expect(AuditEvent.recent_first.first.action).to eq("share")

    sign_out owner
    sign_in member
    get page_path(workspace_slug: workspace.slug, id: page.id)
    expect(response).to have_http_status(:not_found)

    sign_out member
    sign_in owner
    patch permissions_page_path(workspace_slug: workspace.slug, id: page.id),
          params: { page: { permission_mode: "shared_to_workspace" } }
    sign_out owner
    sign_in member
    get page_path(workspace_slug: workspace.slug, id: page.id)
    expect(response).to have_http_status(:ok)

    sign_out member
    sign_in owner
    patch permissions_page_path(workspace_slug: workspace.slug, id: page.id),
          params: { page: { permission_mode: "specific_users", shared_user_ids: [ member.id ] } }
    sign_out owner

    sign_in member
    get page_path(workspace_slug: workspace.slug, id: page.id)
    expect(response).to have_http_status(:ok)

    sign_out member
    sign_in outsider
    get page_path(workspace_slug: workspace.slug, id: page.id)
    expect(response).to have_http_status(:not_found)
  end

  it "blocks cross-workspace page access attempts" do
    owner = User.create!(email: "page-owner-cross@example.com", password: "password123")
    intruder = User.create!(email: "page-intruder-cross@example.com", password: "password123")
    workspace = Workspace.create!(name: "Cross", slug: "cross")
    other_workspace = Workspace.create!(name: "Other", slug: "other")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    Membership.create!(workspace: other_workspace, user: intruder, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Protected")

    sign_in intruder
    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:not_found)
  end

  it "renders global shortcut UI containers on page view" do
    owner = User.create!(email: "page-shortcuts-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Shortcuts", slug: "shortcuts")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Shortcuts page")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("notae-shell is-layout-hydrating")
    expect(response.body).to include("notae-sidebar-scroll")
    expect(response.body).to include("notae-content-scroll")
    expect(response.body).to include("notae-ai-rail")
    expect(response.body).to include("Quick switcher")
    expect(response.body).to include("Keyboard shortcuts")
    expect(response.body).to include("Cmd/Ctrl + K")
  end

  it "renders the create workspace dialog outside the sidebar container" do
    owner = User.create!(email: "page-workspace-dialog-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Workspace dialog", slug: "workspace-dialog")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Workspace dialog page")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    shell = html.at_css(".notae-shell")
    sidebar = html.at_css("aside.notae-sidebar")
    workspace_dialog = html.at_css("[data-shell-target='workspaceDialog']")

    expect(shell).to be_present
    expect(sidebar).to be_present
    expect(workspace_dialog).to be_present
    expect(workspace_dialog.parent).to eq(shell)
    expect(sidebar.at_css("[data-shell-target='workspaceDialog']")).to be_nil
    expect(workspace_dialog["id"]).to eq("notae_workspace_dialog_#{workspace.slug}")
    expect(workspace_dialog).to have_attribute("data-turbo-permanent")
  end

  it "keeps the shared workspace dialog available to both sidebar entry points across same-workspace Turbo navigation" do
    owner = User.create!(email: "page-workspace-dialog-turbo-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Workspace dialog Turbo", slug: "workspace-dialog-turbo")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Workspace dialog Turbo page")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    create_menu_button = html.at_css(".notae-create-menu-button[data-action='click->shell#openWorkspaceDialog']")
    workspace_section_button = html.at_css(".notae-sidebar-section-create[data-action='click->shell#openWorkspaceDialog']")
    workspace_dialog = html.at_css("#notae_workspace_dialog_#{workspace.slug}[data-shell-target='workspaceDialog']")

    expect(create_menu_button&.text.to_s).to include("New Workspace")
    expect(workspace_section_button).to be_present
    expect(workspace_dialog).to have_attribute("data-turbo-permanent")

    get workspace_library_path(workspace_slug: workspace.slug),
        headers: {
          "X-Turbo-Request-Id" => "workspace-dialog-regression",
          "HTTP_REFERER" => page_url(workspace_slug: workspace.slug, id: page.id)
        }

    expect(response).to have_http_status(:ok)
    turbo_html = Nokogiri::HTML(response.body)
    dialog_placeholder = turbo_html.at_css("#notae_workspace_dialog_#{workspace.slug}")

    expect(turbo_html.at_css("[data-notae-shell-placeholder='sidebar']")).to be_present
    expect(dialog_placeholder).to be_present
    expect(dialog_placeholder).to have_attribute("data-turbo-permanent")
    expect(dialog_placeholder["data-notae-shell-placeholder"]).to eq("workspace-dialog")
  end

  it "keeps the ai rail workspace shell stable and updates page context in layout metadata" do
    owner = User.create!(email: "page-ai-rail-context-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Page AI rail context", slug: "page-ai-rail-context")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Page AI rail context")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    body = html.at_css("body")
    ai_rail_shell = html.at_css("#notae_ai_rail_shell_#{workspace.slug}")
    ai_rail_frame = ai_rail_shell&.at_css("turbo-frame#ai_rail_panel")

    expect(body["data-ai-rail-workspace-slug-value"]).to eq(workspace.slug)
    expect(body["data-ai-rail-current-page-id-value"]).to eq(page.id.to_s)
    expect(body["data-ai-rail-panel-src-value"]).to eq(
      workspace_ai_assistant_panel_path(workspace_slug: workspace.slug, current_page_id: page.id)
    )
    expect(ai_rail_shell).to be_present
    expect(ai_rail_shell["data-turbo-permanent"]).to eq("")
    expect(ai_rail_frame).to be_present
    expect(ai_rail_frame["data-ai-rail-loader-src-value"]).to eq(
      workspace_ai_assistant_panel_path(workspace_slug: workspace.slug, current_page_id: page.id)
    )
  end

  it "reuses permanent workspace chrome instead of rendering heavy shell panels on same-workspace turbo visits" do
    owner = User.create!(email: "page-shell-reuse-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Page shell reuse", slug: "page-shell-reuse")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    previous_page = Page.create!(workspace: workspace, created_by: owner, title: "Previous page")
    page = Page.create!(workspace: workspace, created_by: owner, title: "Target page")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id),
        headers: {
          "HTTP_REFERER" => page_url(workspace_slug: workspace.slug, id: previous_page.id),
          "X-Turbo-Request-Id" => "same-workspace-navigation"
        }

    expect(response).to have_http_status(:ok)

    html = Nokogiri::HTML(response.body)
    sidebar_shell = html.at_css("#notae_sidebar_shell_#{workspace.slug}")
    notification_shell = html.at_css("#notae_notification_bar_#{workspace.slug}")
    ai_rail_shell = html.at_css("#notae_ai_rail_shell_#{workspace.slug}")

    expect(html.text).to include("Target page")
    expect(sidebar_shell).to be_present
    expect(sidebar_shell["data-turbo-permanent"]).to eq("")
    expect(sidebar_shell["data-notae-shell-placeholder"]).to eq("sidebar")
    expect(sidebar_shell.at_css(".notae-sidebar-scroll")).to be_nil
    expect(notification_shell).to be_present
    expect(notification_shell["data-turbo-permanent"]).to eq("")
    expect(notification_shell["data-notae-shell-placeholder"]).to eq("notification-bar")
    expect(notification_shell.element_children).to be_empty
    expect(ai_rail_shell).to be_present
    expect(ai_rail_shell["data-turbo-permanent"]).to eq("")
    expect(ai_rail_shell["data-notae-shell-placeholder"]).to eq("ai-rail")
    expect(ai_rail_shell.element_children).to be_empty
  end

  it "renders the full shell on turbo visits that cross workspaces" do
    owner = User.create!(email: "page-cross-workspace-shell-owner@example.com", password: "password123")
    source_workspace = Workspace.create!(name: "Source shell", slug: "source-shell")
    target_workspace = Workspace.create!(name: "Target shell", slug: "target-shell")
    Membership.create!(workspace: source_workspace, user: owner, role: :owner)
    Membership.create!(workspace: target_workspace, user: owner, role: :owner)
    source_page = Page.create!(workspace: source_workspace, created_by: owner, title: "Source page")
    target_page = Page.create!(workspace: target_workspace, created_by: owner, title: "Target page")
    sign_in owner

    get page_path(workspace_slug: target_workspace.slug, id: target_page.id),
        headers: {
          "HTTP_REFERER" => page_url(workspace_slug: source_workspace.slug, id: source_page.id),
          "X-Turbo-Request-Id" => "cross-workspace-navigation"
        }

    expect(response).to have_http_status(:ok)

    html = Nokogiri::HTML(response.body)
    sidebar_shell = html.at_css("#notae_sidebar_shell_#{target_workspace.slug}")
    ai_rail_shell = html.at_css("#notae_ai_rail_shell_#{target_workspace.slug}")

    expect(sidebar_shell).to be_present
    expect(sidebar_shell["data-notae-shell-placeholder"]).to be_nil
    expect(sidebar_shell.at_css(".notae-sidebar-scroll")).to be_present
    expect(ai_rail_shell).to be_present
    expect(ai_rail_shell["data-notae-shell-placeholder"]).to be_nil
    expect(ai_rail_shell.at_css("turbo-frame#ai_rail_panel")).to be_present
  end

  it "renders mobile-ready page header action labels for icon-only controls" do
    owner = User.create!(email: "page-mobile-header-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Mobile page header", slug: "mobile-page-header")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Mobile page header")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('aria-label="Add icon"')
    expect(response.body).to include('aria-label="Add cover"')
    expect(response.body).to include('aria-label="Add comment"')
    expect(response.body).to include('class="notae-page-header-action-label"')
    expect(response.body).to include('class="notae-page-header-link-label"')
  end

  it "keeps mobile page titles wrapping and topbar menus mutually exclusive" do
    owner = User.create!(email: "page-mobile-title-wrap-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Mobile title wrap", slug: "mobile-title-wrap")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "A deliberately long mobile page title that should wrap cleanly")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    title_field = html.at_css("textarea.notae-page-title-input[name='page[title]']")

    expect(title_field).to be_present
    expect(title_field["wrap"]).not_to eq("off")
    expect(response.body).to include('data-action="toggle->shell#syncTopbarMenus lazy-panel:loaded->actions-menu#refresh"')
    expect(response.body).to include('data-action="toggle->shell#syncTopbarMenus lazy-panel:loaded->options-menu#refresh"')
    expect(response.body).to include('data-action="toggle->shell#syncTopbarMenus"')

    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read
    expect(stylesheet).to match(
      /\.notae-shell\.is-mobile-viewport \.notae-page-title-input \{\n(?:  .+\n)*?  height: auto;\n(?:  .+\n)*?  min-height: calc\(1\.1em \+ 0\.22rem\);\n(?:  .+\n)*?  white-space: normal;\n  overflow-wrap: anywhere;\n  word-break: break-word;\n\}/
    )
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-doc-editor:not(.is-code-block) .ProseMirror {\n  max-width: 100%;\n  overflow-wrap: anywhere;\n  word-break: break-word;\n}")
    expect(stylesheet).to include(".notae-actions-mobile-nav-button-label {\n  flex: 1 1 auto;\n  display: block;\n  min-width: 0;\n  white-space: normal;\n  overflow-wrap: anywhere;\n  word-break: break-word;\n  line-height: 1.3;\n  color: inherit;\n  -webkit-text-fill-color: currentColor;\n}")
    expect(stylesheet).to include(".notae-options-mobile-nav-button-label {\n  flex: 1 1 auto;\n  display: block;\n  min-width: 0;\n  white-space: normal;\n  overflow-wrap: anywhere;\n  word-break: break-word;\n  line-height: 1.3;\n  color: inherit;\n  -webkit-text-fill-color: currentColor;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-comments-panel,\n.notae-shell.is-mobile-viewport .notae-options-panel,\n.notae-shell.is-mobile-viewport .notae-actions-panel {\n  position: fixed;\n  left: calc(env(safe-area-inset-left, 0px) + var(--notae-overlay-mobile-gutter));\n  right: calc(env(safe-area-inset-right, 0px) + var(--notae-overlay-mobile-gutter));\n  width: var(--notae-overlay-mobile-width);\n  max-width: var(--notae-overlay-mobile-width);\n  min-width: var(--notae-overlay-mobile-width);\n  box-sizing: border-box;\n  top: var(--notae-overlay-mobile-top);\n  max-height: var(--notae-overlay-mobile-max-height);\n  overscroll-behavior: contain;\n  touch-action: pan-y;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-comments-panel {\n  overflow-x: hidden;\n  z-index: 124;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-page-header-link[data-action*=\"openCommentsMenu\"] {\n  display: none;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-page-header-tools,\n.notae-shell.is-mobile-viewport .notae-db-header-tools {\n  opacity: 1;\n  transform: none;\n  pointer-events: auto;\n  flex-wrap: nowrap;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-actions-panel.is-mobile-drilldown .notae-actions-mobile-panes {\n  display: grid;\n  grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);\n  width: 200%;")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-options-panel.is-mobile-drilldown .notae-options-mobile-panes {\n  display: grid;\n  grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);\n  width: 200%;")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-create-menu,\n.notae-shell.is-mobile-viewport .notae-library-popover-panel,\n.notae-shell.is-mobile-viewport .notae-people-add-panel,\n.notae-shell.is-mobile-viewport .notae-page-tab-menu-panel,\n.notae-shell.is-mobile-viewport .notae-kalendarium-calendar-popover,\n.notae-shell.is-mobile-viewport .notae-kalendarium-project-popover {\n  min-width: min(18rem, var(--notae-overlay-mobile-width));")
    expect(stylesheet).to include("  max-height: var(--notae-overlay-panel-max-height);\n  box-sizing: border-box;\n  overflow-x: hidden;\n  overflow-y: auto;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-actions-panel.is-mobile-drilldown {\n  display: block;\n  overflow-x: clip;\n  overflow-y: auto;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-options-panel.is-mobile-drilldown {\n  display: block;\n  overflow-x: clip;\n  overflow-y: auto;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-actions-panel.is-mobile-drilldown .notae-actions-mobile-pane {\n  display: block;\n  min-width: 0;\n  max-width: 100%;\n  box-sizing: border-box;\n  overflow-x: hidden;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-options-panel.is-mobile-drilldown .notae-options-mobile-pane {\n  display: block;\n  min-width: 0;\n  max-width: 100%;\n  box-sizing: border-box;\n  overflow-x: hidden;\n}")
    expect(stylesheet).to include(".notae-block-menu-panel {\n  position: absolute;")
    expect(stylesheet).to include("  overscroll-behavior: contain;\n  -webkit-overflow-scrolling: touch;\n")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-block-menu-panel {\n  width: min(340px, calc(100vw - 1rem));")
    expect(stylesheet).to include("  touch-action: pan-y;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport.is-block-menu-open .notae-content-scroll {\n  overflow: hidden;\n  overscroll-behavior: none;\n}")
  end

  it "ships dark-theme editor overrides so focused nota text stays readable" do
    owner = User.create!(
      email: "page-dark-editor-owner@example.com",
      password: "password123",
      theme_preference: "dark"
    )
    workspace = Workspace.create!(name: "Dark editor", slug: "dark-editor")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Dark editor page")
    Block.create!(workspace: workspace, page: page, created_by: owner, block_type: "paragraph")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("notae-theme-dark")
    document = Nokogiri::HTML.parse(response.body)
    expect(document.at_css(".notae-doc-editor")).to be_present

    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read
    expect(stylesheet).to include("body.notae-theme-dark .notae-doc-block.is-focused .notae-doc-editor .ProseMirror")
    expect(stylesheet).to include("body.notae-theme-dark .notae-doc-editor.is-callout .ProseMirror")
    expect(stylesheet).to include("body.notae-theme-dark .notae-doc-editor.is-color-blue .ProseMirror")
    expect(stylesheet).to include("body.notae-theme-system .notae-doc-block.is-focused .notae-doc-editor .ProseMirror")
  end

  it "keeps topbar menus above page cover controls" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include(".notae-page-cover-controls {\n  position: absolute;")
    expect(stylesheet).to include("  z-index: var(--notae-layer-popover-region);")
    expect(stylesheet).to include(<<~CSS)
      .notae-topbar:has(.notae-actions-menu[open]),
      .notae-topbar:has(.notae-options-menu[open]),
      .notae-topbar:has(.notae-comments-menu[open]),
      .notae-topbar:has(.notae-topbar-templates[open]) {
        position: relative;
        z-index: var(--notae-layer-popover-parent);
    CSS
  end

  it "uses shared heading scale tokens for major page titles" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include("  --notae-heading-display: clamp(2.6rem, 5vw, 4.1rem);\n")
    expect(stylesheet).to include("  --notae-heading-hero: clamp(2.8rem, 6vw, 5rem);\n")
    expect(stylesheet).to include(".notae-workspace-home-hero h1 {\n  margin: 0;\n  max-width: 10ch;\n  font-size: var(--notae-heading-hero);")
    expect(stylesheet).to include(".notae-page-title-input {\n  min-height: calc(1.08em + 0.42rem);\n  height: calc(1.08em + 0.42rem);\n  padding-bottom: 0.42rem;\n  font-size: var(--notae-heading-display);")
  end

  it "uses darker label text for primary buttons in dark themes" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include("body.notae-theme-dark .notae-chip-button.is-primary,")
    expect(stylesheet).to include("body.notae-theme-dark button[type=\"submit\"].notae-chip-button.notae-chip-button-primary,")
    expect(stylesheet).to include("body.notae-theme-system .notae-chip-button.is-primary,")
    expect(stylesheet).to include("body.notae-theme-system button[type=\"submit\"].notae-chip-button.notae-chip-button-primary,")
  end

  it "keeps mobile-only shell controls hidden until their viewport or state is active" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include(".notae-mobile-toggle,\n.notae-sidebar-close,\n.notae-ai-rail-reopen {\n  display: none;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-mobile-toggle,\n.notae-shell.is-mobile-viewport .notae-sidebar-close,\n.notae-shell.is-ai-rail-collapsed .notae-ai-rail-reopen {\n  display: inline-flex;\n}")
  end

  it "keeps mobile navigation and AI controls large enough to select comfortably" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include("--notae-mobile-menu-icon-size: 1.36rem;")
    expect(stylesheet).to include("--notae-mobile-open-button-size: 3.14rem;")
    expect(stylesheet).to include("--notae-ai-mobile-floating-size: 3.35rem;")
    expect(stylesheet).to include("--notae-ai-mobile-floating-icon-size: 1.92rem;")
    expect(stylesheet).to include(".notae-mobile-tabbar-icon {\n    width: var(--notae-mobile-menu-icon-size);\n    height: var(--notae-mobile-menu-icon-size);")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-mobile-toggle {\n    width: var(--notae-mobile-open-button-size);\n    height: var(--notae-mobile-open-button-size);")
    expect(stylesheet).to include(".notae-shell.is-ai-compact-viewport .notae-ai-floating-toggle {\n  display: inline-flex;\n  width: var(--notae-ai-mobile-floating-size);")
  end

  it "uses larger compact AI text while hiding nonessential intro copy on mobile" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include("--notae-ai-mobile-text: 0.86rem;")
    expect(stylesheet).to include("--notae-ai-mobile-small-text: 0.74rem;")
    expect(stylesheet).to include(".notae-shell.is-ai-compact-viewport .notae-ai-rail > .notae-ai-card > .notae-ai-copy {\n  display: none;\n}")
    expect(stylesheet).to include(".notae-shell.is-ai-compact-viewport .notae-ai-message-body,\n.notae-shell.is-ai-compact-viewport .notae-ai-result-text {\n  font-size: var(--notae-ai-mobile-text);")
  end

  it "prevents long mobile sidebar titles from creating horizontal drawer scroll" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include(".notae-sidebar-page-title {\n  display: inline-flex;\n  align-items: center;")
    expect(stylesheet).to include("--notae-mobile-sidebar-width: min(88vw, 336px);")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-sidebar {\n  position: fixed;\n  inset: 0 auto 0 0;\n  width: var(--notae-mobile-sidebar-width);\n  max-width: var(--notae-mobile-sidebar-width);\n  min-width: 0;\n  contain: layout paint;\n  overflow-x: hidden;\n  overscroll-behavior-x: none;\n  touch-action: pan-y;")
    expect(stylesheet).to include("body.notae-sidebar-open {\n  max-width: 100vw;\n  overflow: hidden;\n  overscroll-behavior: none;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-sidebar,\n.notae-shell.is-mobile-viewport .notae-sidebar * {\n  box-sizing: border-box;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-sidebar-main,\n.notae-shell.is-mobile-viewport .notae-sidebar-header,\n.notae-shell.is-mobile-viewport .notae-sidebar-scroll,")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-sidebar-scroll {\n  overscroll-behavior: contain;\n  touch-action: pan-y;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-sidebar-list.is-indented {\n  width: 100%;\n  padding-left: 0.45rem;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-sidebar-link,\n.notae-shell.is-mobile-viewport .notae-sidebar-page-title,\n.notae-shell.is-mobile-viewport .notae-sidebar-link-label,\n.notae-shell.is-mobile-viewport .notae-user-label {\n  min-width: 0;\n  max-width: 100%;\n  overflow: hidden;\n  text-overflow: ellipsis;\n  white-space: nowrap;\n}")
    expect(stylesheet).to include(".notae-shell.is-mobile-viewport .notae-sidebar-page-title {\n  display: block;\n}")
  end

  it "uses high-contrast hover text for dark topbar menus" do
    stylesheet = Rails.root.join("app/assets/stylesheets/application.css").read

    expect(stylesheet).to include("body.notae-theme-dark .notae-actions-row:not(.is-disabled) .notae-actions-row-button:hover,\nbody.notae-theme-dark .notae-actions-row:not(.is-disabled) .notae-actions-row-button:focus-visible,\nbody.notae-theme-dark .notae-actions-row:not(.is-disabled) .notae-actions-row-link:hover,\nbody.notae-theme-dark .notae-actions-row:not(.is-disabled) .notae-actions-row-link:focus-visible {\n  background: #262d35;\n  color: var(--notae-text-strong);")
    expect(stylesheet).to include("body.notae-theme-dark .notae-options-list-item:is(:hover, :focus-within) {\n  background: #242a31;\n  border-color: #36404b;\n  color: var(--notae-text-strong);")
    expect(stylesheet).to include("  body.notae-theme-system .notae-actions-row:not(.is-disabled) .notae-actions-row-button:hover,\n  body.notae-theme-system .notae-actions-row:not(.is-disabled) .notae-actions-row-button:focus-visible,\n  body.notae-theme-system .notae-actions-row:not(.is-disabled) .notae-actions-row-link:hover,\n  body.notae-theme-system .notae-actions-row:not(.is-disabled) .notae-actions-row-link:focus-visible {\n    background: #262d35;\n    color: var(--notae-text-strong);")
  end

  it "includes the compiled app stylesheet and keeps the tailwind entrypoint present" do
    tailwind_entrypoint = Rails.root.join("app/assets/tailwind/application.css")
    expect(tailwind_entrypoint).to exist
    expect(tailwind_entrypoint.read).to include('@import "tailwindcss";')

    owner = User.create!(email: "page-tailwind-layout-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Tailwind layout", slug: "tailwind-layout")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    Page.create!(workspace: workspace, created_by: owner, title: "Tailwind page")
    sign_in owner

    get workspace_path(workspace.slug)

    expect(response).to have_http_status(:ok)
    expect(response.body).to match(%r{href="[^"]*/assets/application[^"]*\.css"})
  end

  it "renders sidebar create menu with Nota, grid, meeting, and workspace options plus icons" do
    owner = User.create!(email: "page-sidebar-create-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Sidebar create", slug: "sidebar-create")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    Page.create!(workspace: workspace, created_by: owner, title: "Landing")
    sign_in owner

    get workspace_path(workspace.slug)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("New Nota")
    expect(response.body).to include("New grid")
    expect(response.body).to include("New meeting")
    expect(response.body).to include("New Workspace")
    expect(response.body).to include("notae-create-menu")
    expect(response.body).to include("notae-create-menu-button")
    expect(response.body).to include("notae-create-menu-icon-page")
    expect(response.body).to include("notae-create-menu-icon-database")
    expect(response.body).to include("notae-create-menu-icon-meeting")
    expect(response.body).to include("notae-create-menu-icon-workspace")
    expect(response.body).to include("data-shell-target=\"workspaceDialog\"")
  end

  it "renders iconized sidebar links and collapsed dock quick links" do
    owner = User.create!(email: "page-sidebar-icon-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Sidebar icons", slug: "sidebar-icons")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    sign_in owner

    get workspace_path(workspace.slug)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("notae-sidebar-link-content")
    expect(response.body).to include("notae-sidebar-nav-icon")
    expect(response.body).to include("notae-sidebar-link-label\">Home")
    expect(response.body).to include("notae-sidebar-link-label\">Kalendārium")
    expect(response.body).to include("notae-sidebar-link-label\">Meetings")
    expect(response.body).to include("notae-sidebar-link-label\">AI Conversation History")
    expect(response.body).to include("notae-sidebar-link-label\">Settings")
    expect(response.body).to include("notae-sidebar-link-label\">Trash")

    doc = Nokogiri::HTML.parse(response.body)
    dock_links = doc.css(".notae-sidebar-dock-link")
    expect(dock_links.size).to be >= 7
    expect(dock_links.map { |link| link["title"] }).to include("Home", "Search", "Library", "Kalendārium", "Meetings", "Settings")
    expect(dock_links).to all(satisfy { |link| link["data-turbo-prefetch"] == "false" })
    expect(doc.css(".notae-sidebar-link[href]")).to all(satisfy { |link| link["data-turbo-prefetch"] == "false" })
  end

  it "renders the mobile tabbar with primary workspace navigation links" do
    owner = User.create!(email: "page-mobile-tabbar-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Mobile nav", slug: "mobile-nav")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    sign_in owner

    get workspace_path(workspace.slug)

    expect(response).to have_http_status(:ok)

    doc = Nokogiri::HTML.parse(response.body)
    mobile_tabbar = doc.at_css(".notae-mobile-tabbar")
    expect(mobile_tabbar).to be_present

    tabbar_links = mobile_tabbar.css(".notae-mobile-tabbar-link[href]")
    expect(tabbar_links.map { |link| link.text.strip }).to include("Home", "Search", "Calendar", "Library")
    expect(tabbar_links.map { |link| link.text.strip }).not_to include("Mail")
    expect(tabbar_links.map { |link| link["href"] }).to include(
      workspace_path(workspace.slug),
      workspace_search_path(workspace_slug: workspace.slug),
      kalendarium_path(workspace_slug: workspace.slug),
      workspace_library_path(workspace_slug: workspace.slug)
    )
    expect(tabbar_links).to all(satisfy { |link| link["data-turbo-prefetch"] == "false" })
  end

  it "lists only explicit meeting-note pages in the sidebar meetings section" do
    owner = User.create!(email: "page-sidebar-meeting-kind-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Sidebar meeting kind", slug: "sidebar-meeting-kind")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    Page.create!(workspace: workspace, created_by: owner, title: "Weekly meeting notes", page_kind: "meeting_note")
    Page.create!(workspace: workspace, created_by: owner, title: "Meeting prep checklist", page_kind: "nota")
    sign_in owner

    get workspace_path(workspace.slug)

    expect(response).to have_http_status(:ok)
    get workspace_sidebar_sections_path(workspace_slug: workspace.slug)
    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML.parse(response.body)
    meetings_section = document.css(".notae-sidebar-section").find { |section| section.at_css(".notae-sidebar-label")&.text.to_s.strip == "Meetings" }
    expect(meetings_section).to be_present
    section_text = meetings_section.text
    expect(section_text).to include("Weekly meeting notes")
    expect(section_text).not_to include("Meeting prep checklist")
  end

  it "keeps create redirects working even if another workspace has a blank slug" do
    owner = User.create!(email: "page-create-blank-slug-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Create target", slug: "create-target")
    stale_workspace = Workspace.create!(name: "Stale workspace", slug: "stale-workspace")
    stale_workspace.update_column(:slug, "")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    Membership.create!(workspace: stale_workspace, user: owner, role: :owner)
    sign_in owner

    post pages_path(workspace_slug: workspace.slug), params: { page: { title: "Created from menu" } }

    created_page = Page.order(created_at: :desc).first
    expect(created_page.title).to eq("Created from menu")
    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: created_page.id))

    follow_redirect!
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Created from menu")
  end

  it "renders grids in the sidebar with each grid icon appended to the title" do
    owner = User.create!(email: "page-sidebar-grid-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Sidebar grids", slug: "sidebar-grids")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    Database.create!(workspace: workspace, name: "Campaign grid", icon: "🧠")
    sign_in owner

    get workspace_path(workspace.slug)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Grids")

    get workspace_sidebar_sections_path(workspace_slug: workspace.slug)
    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    grid_link = html.css(".notae-sidebar-section").find do |section|
      section.text.include?("Grids")
    end&.at_css("a[href='#{database_path(workspace_slug: workspace.slug, id: workspace.databases.first.id)}']")

    expect(grid_link).to be_present
    expect(grid_link.at_css(".notae-sidebar-page-title")&.text&.squish).to include("Campaign grid")
    expect(grid_link.at_css(".notae-icon-renderer-glyph")&.text&.strip).to eq("🧠")
  end

  it "renders collapsible sidebar sections with inline create actions where supported" do
    owner = User.create!(email: "page-sidebar-sections-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Sidebar sections", slug: "sidebar-sections")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    Page.create!(workspace: workspace, created_by: owner, title: "Alpha note")
    Page.create!(workspace: workspace, created_by: owner, title: "Weekly meeting notes", page_kind: "meeting_note")
    Database.create!(workspace: workspace, name: "Projects")
    Workspace.create!(name: "Secondary workspace", slug: "secondary-workspace")
    Favorite.create!(user: owner, workspace: workspace, favoritable: workspace.pages.find_by!(title: "Alpha note"))
    sign_in owner

    get workspace_path(workspace.slug)

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML.parse(response.body)

    {
      "Workspaces" => "#{workspace.slug}:workspaces",
      "Notarum" => "#{workspace.slug}:notarum",
      "Grids" => "#{workspace.slug}:grids",
      "Meetings" => "#{workspace.slug}:meetings",
      "Favorites" => "#{workspace.slug}:favorites"
    }.each do |label, key|
      section = document.css(".notae-sidebar-section").find do |node|
        node.at_css(".notae-sidebar-label")&.text.to_s.strip == label
      end
      expect(section).to be_present
      expect(section["data-controller"]).to include("sidebar-section")
      expect(section["data-sidebar-section-key-value"]).to eq(key)

      toggle = section.at_css(".notae-sidebar-section-toggle")
      expect(toggle).to be_present
      expect(toggle["data-action"]).to include("sidebar-section#toggle")
      expect(toggle["aria-expanded"]).to eq("true")
      expect(toggle.at_css('.notae-sidebar-section-chevron[data-notae-icon="chevron_down"] svg')).to be_present

      create_button = section.at_css("button.notae-sidebar-section-create")
      if [ "Favorites" ].include?(label)
        expect(create_button).to be_nil
      else
        expect(create_button).to be_present
        expect(create_button.at_css('[data-notae-icon="plus"] svg')).to be_present
      end
    end

    workspaces_section = document.css(".notae-sidebar-section").find { |node| node.at_css(".notae-sidebar-label")&.text.to_s.strip == "Workspaces" }
    workspaces_create_button = workspaces_section.at_css("button.notae-sidebar-section-create")
    expect(workspaces_create_button["data-action"]).to include("shell#openWorkspaceDialog")

    notes_section = document.css(".notae-sidebar-section").find { |node| node.at_css(".notae-sidebar-label")&.text.to_s.strip == "Notarum" }
    expect(notes_section.at_css("input[name='page[title]']")["value"]).to eq("Untitled")

    grids_section = document.css(".notae-sidebar-section").find { |node| node.at_css(".notae-sidebar-label")&.text.to_s.strip == "Grids" }
    expect(grids_section.at_css("input[name='quick_create']")["value"]).to eq("1")
    expect(grids_section.at_css("input[name='database[name]']")["value"]).to eq("Untitled grid")

    meetings_section = document.css(".notae-sidebar-section").find { |node| node.at_css(".notae-sidebar-label")&.text.to_s.strip == "Meetings" }
    expect(meetings_section.at_css("input[name='page[title]']")["value"]).to eq("Meeting notes")
    expect(meetings_section.at_css("input[name='page[page_kind]']")["value"]).to eq("meeting_note")

    get workspace_sidebar_sections_path(workspace_slug: workspace.slug)
    expect(response).to have_http_status(:ok)
    favorites_document = Nokogiri::HTML.parse(response.body)
    favorites_section = favorites_document.css(".notae-sidebar-section").find { |node| node.at_css(".notae-sidebar-label")&.text.to_s.strip == "Favorites" }
    expect(favorites_section.text).to include("Alpha note")
  end

  it "renders a document-first page canvas with topbar options menu" do
    owner = User.create!(email: "page-document-layout-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Document layout", slug: "document-layout")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "New page")
    parent_block = page.blocks.create!(workspace: workspace, created_by: owner, block_type: "paragraph")
    page.blocks.create!(workspace: workspace, created_by: owner, parent_block: parent_block, block_type: "todo_list")
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Options")
    expect(response.body).to include("Actions")
    expect(response.body).to include("notae-actions-menu")
    expect(response.body).to include("notae-doc-canvas")
    expect(response.body).to include("notae-page-title-input")
    expect(response.body).to include('data-controller="lazy-panel"')
    expect(response.body).to include(panel_page_block_path(workspace_slug: workspace.slug, page_id: page.id, id: parent_block.id))
    expect(response.body).not_to include("Turn into")
    expect(response.body).not_to include("Block equation")
    expect(response.body).not_to include("Synced block")
    expect(response.body).not_to include("Heading 4")
    expect(response.body).not_to include("Toggle heading 1")
    expect(response.body).not_to include("Toggle heading 2")
    expect(response.body).not_to include("Toggle heading 3")

    html = Nokogiri::HTML(response.body)
    title_field = html.at_css("textarea.notae-page-title-input[name='page[title]']")
    expect(title_field).to be_present
    expect(title_field["rows"]).to eq("1")
    expect(html.css("form.notae-doc-add-form").size).to eq(1)
    expect(html.at_css("form.notae-doc-add-form.is-child")).to be_nil

    get panel_page_block_path(workspace_slug: workspace.slug, page_id: page.id, id: parent_block.id)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Turn into")
    expect(response.body).to include("Block equation")
    expect(response.body).to include("Synced block")
    expect(response.body).to include("Heading 4")
  end

  it "renders a newly opened empty page without reloading blocks after creating the starter paragraph" do
    owner = User.create!(email: "page-empty-first-open-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Empty first open", slug: "empty-first-open")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Fresh page")
    sign_in owner

    block_load_queries = []
    sql_probe = lambda do |_name, _started, _finished, _unique_id, payload|
      next if payload[:name].to_s == "SCHEMA"
      next if payload[:cached]

      sql = payload[:sql].to_s.squish
      block_load_queries << sql if sql.match?(/\ASELECT "?blocks"?\.\* FROM "?blocks"?/i)
    end

    ActiveSupport::Notifications.subscribed(sql_probe, "sql.active_record") do
      get page_path(workspace_slug: workspace.slug, id: page.id)
    end

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("notae-doc-canvas")

    starter_block = page.blocks.active.sole
    expect(response.body).to include(%(data-block-editor-block-id-value="#{starter_block.id}"))
    expect(block_load_queries.size).to eq(1)
  end

  it "renders embedded page previews without full page chrome and keeps block actions embedded" do
    owner = User.create!(email: "page-embedded-preview-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Embedded page preview", slug: "embedded-page-preview")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Embedded page")
    block = page.blocks.create!(workspace: workspace, created_by: owner, block_type: "paragraph")
    page.update!(icon: "📘", cover_preset_key: Page::COVER_PRESET_KEYS.first)
    sign_in owner

    get page_path(workspace_slug: workspace.slug, id: page.id, embedded: 1)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("notae-shell-embedded")
    expect(response.body).not_to include("--notae-workspace-color:")
    expect(response.body).not_to include("notae-topbar")
    expect(response.body).not_to include("notae-actions-menu")
    expect(response.body).not_to include("notae-options-menu")
    expect(response.body).not_to include("notae-page-cover")
    expect(response.body).not_to include("notae-doc-header")
    expect(response.body).not_to include("notae-page-title-input")
    expect(response.body).to include("notae-doc-backlinks")
    expect(response.body).not_to include("Change cover")
    expect(response.body).not_to include("notae-doc-add-form")
    expect(response.body).not_to include("notae-doc-handle")
    expect(response.body).not_to include("notae-block-menu-trigger")

    document = Nokogiri::HTML.parse(response.body)
    expect(document.css("form.notae-doc-add-form")).to be_empty
    expect(document.css(".notae-doc-handle")).to be_empty
    expect(document.css(".notae-block-menu-trigger")).to be_empty
    expect(response.body).to include(page_block_path(workspace_slug: workspace.slug, page_id: page.id, id: block.id, embedded: 1))
    expect(response.body).not_to include(command_page_block_path(workspace_slug: workspace.slug, page_id: page.id, id: block.id, embedded: 1))
  end

  it "truncates split pane titles and keeps split controls visible" do
    owner = User.create!(email: "page-split-pane-title-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Page split pane title", slug: "page-split-pane-title")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    host_page = Page.create!(workspace: workspace, created_by: owner, title: "Host page")
    linked_page = Page.create!(workspace: workspace, created_by: owner, title: "Linked grid shell")
    database_name = "This grid title should truncate after thirty characters"
    database = Database.create!(workspace: workspace, name: database_name, linked_page: linked_page)
    sign_in owner

    get page_path(
      workspace_slug: workspace.slug,
      id: host_page.id,
      split_page_id: linked_page.id,
      split_source: "block"
    )

    expect(response).to have_http_status(:ok)

    html = Nokogiri::HTML.parse(response.body)
    split_title = html.at_css(".notae-db-split-pane-title")
    expect(split_title).to be_present
    expect(split_title["title"]).to eq(database_name)
    expect(split_title.text.squish).to include(ActionController::Base.helpers.truncate(database_name, length: 30))

    split_actions = html.at_css(".notae-db-split-pane-actions")
    expect(split_actions).to be_present
    expect(split_actions.text).to include("Open full")
    expect(split_actions.at_css("a[title='Close side peek']")).to be_present
    open_full_link = split_actions.at_css("a.notae-chip-button")
    expect(open_full_link).to be_present
    expect(open_full_link["href"]).to eq(database_path(workspace_slug: workspace.slug, id: database.id))
    expect(open_full_link["target"]).to be_nil

    split_frame = html.at_css(".notae-db-split-frame")
    expect(split_frame).to be_present
    expect(split_frame["src"]).to eq(database_path(workspace_slug: workspace.slug, id: database.id, embedded: "1"))
  end

  it "keeps embedded page redirects when creating blocks from split previews" do
    owner = User.create!(email: "page-embedded-block-create-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Embedded block create", slug: "embedded-block-create")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Embedded block page")
    sign_in owner

    expect do
      post page_blocks_path(workspace_slug: workspace.slug, page_id: page.id, embedded: 1),
           params: { block: { block_type: "paragraph" } }
    end.to change { page.blocks.count }.by(1)

    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: page.id, embedded: 1))
  end

  it "updates actions settings on a page and duplicates the page with blocks" do
    owner = User.create!(email: "page-actions-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Actions", slug: "actions")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Action page")
    page.blocks.create!(workspace: workspace, created_by: owner, block_type: "paragraph")
    sign_in owner

    patch page_path(workspace_slug: workspace.slug, id: page.id),
          params: {
            page: {
              font_style: "mono",
              small_text: "true",
              full_width: "true",
              suggest_edits: "true",
              locked: "true"
            }
          }

    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: page.id))
    expect(page.reload.font_style).to eq("mono")
    expect(page.small_text).to be(true)
    expect(page.full_width).to be(true)
    expect(page.suggest_edits).to be(true)
    expect(page.locked).to be(true)
    page.update!(root_tab_title: "Overview")

    expect do
      post duplicate_page_path(workspace_slug: workspace.slug, id: page.id)
    end.to change(Page, :count).by(1)
       .and change(Block, :count).by(1)

    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: Page.order(:created_at).last.id))

    duplicated_page = Page.order(:created_at).last
    expect(duplicated_page.title).to eq("Action page (copy)")
    expect(duplicated_page.font_style).to eq("mono")
    expect(duplicated_page.root_tab_title).to eq("Overview")
    expect(duplicated_page.small_text).to be(true)
    expect(duplicated_page.full_width).to be(true)
    expect(duplicated_page.suggest_edits).to be(true)
    expect(duplicated_page.locked).to be(false)
    expect(duplicated_page.blocks.active.count).to eq(1)
  end

  it "updates page appearance toggles as JSON without redirecting through the full page render path" do
    owner = User.create!(email: "page-actions-json-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Actions JSON", slug: "actions-json")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Fast action page")
    sign_in owner

    patch page_path(workspace_slug: workspace.slug, id: page.id),
          params: { page: { full_width: "true" } },
          as: :json

    payload = JSON.parse(response.body)
    expect(response).to have_http_status(:ok)
    expect(response).not_to be_redirect
    expect(response.headers["X-Notae-Perf-Action"]).to eq("PagesController#update")
    expect(payload["full_width"]).to eq(true)
    expect(payload["small_text"]).to eq(false)
    expect(page.reload.full_width).to be(true)
  end

  it "keeps actions and options menus open when requested and renders options icon" do
    owner = User.create!(email: "page-menu-open-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Menu Open", slug: "menu-open")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Menu open page")
    share_link = ShareLink.create!(workspace: workspace, page: page, created_by: owner)
    sign_in owner

    patch page_path(workspace_slug: workspace.slug, id: page.id, actions_menu: "open"),
          params: { page: { small_text: "true" } }
    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: page.id, actions_menu: "open"))
    follow_redirect!
    html = Nokogiri::HTML(response.body)
    expect(html.at_css("#page-actions-menu[open]")).to be_present
    expect(response.body).to include('data-controller="actions-menu page-import lazy-panel"')
    expect(response.body).to include('data-controller="database-view-state page-collaboration"')
    expect(response.body).to include("data-lazy-panel-url-value")
    expect(response.body).not_to include("Current block as MD")
    expect(response.body).not_to include('href="/w/actions/pages/')
    expect(response.body).not_to include("Customize page")
    expect(response.body).not_to include("Turn into wiki")
    expect(response.body).not_to include("Open in Mac app")

    patch permissions_page_path(workspace_slug: workspace.slug, id: page.id, options_menu: "open"),
          params: { page: { permission_mode: "shared_to_workspace" } }
    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: page.id, options_menu: "open"))
    follow_redirect!
    html = Nokogiri::HTML(response.body)
    expect(html.at_css("#page-options-menu[open]")).to be_present
    expect(html.at_css('#page-options-menu summary[aria-label="Options"] [data-notae-icon="settings"] svg')).to be_present
    expect(response.body).to include('data-controller="copy-text options-menu lazy-panel"')
    expect(response.body).not_to include("Public share links")

    get panel_page_path(workspace_slug: workspace.slug, id: page.id, panel: "actions", current_path: page_path(workspace_slug: workspace.slug, id: page.id))
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Import")
    expect(response.body).to include("into Nota")
    expect(response.body).to include("Current block as MD")
    expect(response.body).to include("Version history")
    expect(response.body).to include('data-controller="page-appearance-toggle"')
    expect(response.body).to include('data-page-appearance-toggle-class-value="is-full-width"')

    get panel_page_path(workspace_slug: workspace.slug, id: page.id, panel: "options")
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Permissions")
    expect(response.body).to include("Public share links")
    expect(response.body).to include("Templates")
    expect(response.body).to include('name="share_link[access_level]"')
    expect(response.body).to include("Read-only")
    expect(response.body).to include("Comment")
    expect(response.body).to include("Edit")
    expect(response.body).to include(%(data-copy-text-value="#{public_share_url(token: share_link.token)}"))
    expect(response.body).to include("aria-label=\"Copy link\"")
  end

  it "updates page title from the clean page header" do
    owner = User.create!(email: "page-title-update-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Title update", slug: "title-update")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Untitled")
    sign_in owner

    patch page_path(workspace_slug: workspace.slug, id: page.id),
          params: { page: { title: "Project brief" } }

    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: page.id))
    expect(page.reload.title).to eq("Project brief")
  end

  it "renders redirect notices in the local page flash host instead of the shell top" do
    owner = User.create!(email: "page-inline-flash-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Inline page flash", slug: "inline-page-flash")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Untitled")
    sign_in owner

    patch page_path(workspace_slug: workspace.slug, id: page.id),
          params: { page: { title: "Project brief" } }

    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: page.id))
    follow_redirect!

    html = Nokogiri::HTML(response.body)
    expect(html.at_css("#page_flash_messages .notae-flash.notice")&.text&.strip).to eq("Page updated.")
    expect(html.at_css("#notae_flash_messages .notae-flash")).to be_nil
  end

  it "updates page title through json endpoint for autosave" do
    owner = User.create!(email: "page-title-json-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Title json", slug: "title-json")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Untitled")
    sign_in owner

    patch page_path(workspace_slug: workspace.slug, id: page.id),
          params: { page: { title: "Autosaved title" } },
          as: :json

    expect(response).to have_http_status(:ok)
    body = JSON.parse(response.body)
    expect(body["title"]).to eq("Autosaved title")
    expect(body["sidebar_sections_url"]).to eq(workspace_sidebar_sections_path(workspace_slug: workspace.slug))
    expect(page.reload.title).to eq("Autosaved title")
  end
end
