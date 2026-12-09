require "rails_helper"

RSpec.describe "Page templates", type: :request do
  describe "Debug Tech Checklist" do
    let(:owner) { User.create!(email: "checklist-owner@example.com", password: "password123") }
    let(:workspace) { Workspace.create!(name: "Checklist requests", slug: "checklist-requests") }
    let(:template_path) { instantiate_page_template_path(workspace_slug: workspace.slug, id: "debug_tech_checklist") }
    let(:citation) { "HCO PL 23 AUG 79R, Iss II, rev 24 Jun 88, DEBUG TECH CHECKLIST" }
    let(:notes_doc) do
      { "type" => "doc", "content" => [
        { "type" => "paragraph", "content" => [ { "type" => "text", "text" => "Production data entered." } ] }
      ] }
    end

    before { Membership.create!(workspace: workspace, user: owner, role: :owner) }

    it "creates an independent nota with all the checklist sections and blank notes" do
      sign_in owner
      get workspace_path(workspace.slug)
      picker = Nokogiri::HTML(response.body).at_css("details.notae-nota-template-menu")
      expect(picker.at_css("summary").text).to include("Nota templates")
      expect(picker.at_css("form")["action"]).to eq(template_path)
      expect(picker.at_css("button").text).to eq("Debug Tech Checklist")

      post template_path
      expect(response).to have_http_status(:redirect)
      follow_redirect!
      expect(response).to have_http_status(:ok)

      nota = workspace.pages.find_by!(title: "Debug Tech Checklist")
      sections = nota.blocks.roots.ordered
      expect(sections.map(&:checklist_section_title)).to eq([ citation, "INSPECTION", *("A".."S").map { |letter| "Section #{letter}" } ])
      expect(sections).to all(be_checklist_section)
      expect(sections.flat_map { |section| section.child_blocks.map(&:content_json) }).to eq([ Block::DEFAULT_CONTENT ] * 21)

      document = Nokogiri::HTML(response.body)
      expect(document.css(".notae-checklist-reference [data-controller='block-editor']")).to be_empty
      expect(document.css(".notae-checklist-notes [data-controller='block-editor']").size).to eq(21)
      top_section = document.at_css(".notae-checklist-section")
      expect(top_section.classes).to include("is-full-width")
      expect(top_section.at_css(".notae-checklist-reference").text.strip).to eq(citation)
      data_panel = top_section.at_css(".notae-checklist-notes")
      data_heading = data_panel.at_css("h2")
      expect(data_heading.text).to eq("Data")
      expect(data_panel["aria-labelledby"]).to eq(data_heading["id"])
      expect(data_panel.at_css("[data-block-editor-target='editor']").text.strip).to be_empty

      expect(document.at_css(".notae-checklist-notes[aria-label]")["aria-label"]).to eq("Notes for INSPECTION")
      checklist = document.css(".notae-checklist-reference")
      expect(checklist[1].css("ol li").size).to eq(5)
      expect(checklist.flat_map { |section| section.css("strong").map(&:text) }.grep(/\A[A-S]\d+\./).size).to eq(84)
      expect(checklist.last.text).to include("S2. ARE THERE PEOPLE", "L. Ron Hubbard")

      note = sections.first.child_blocks.first
      patch page_block_path(workspace_slug: workspace.slug, page_id: nota.id, id: note.id),
            params: { block: { content_json: notes_doc } }, as: :json
      expect(response).to have_http_status(:ok)
      expect(note.reload.content_json).to eq(notes_doc)

      get page_path(workspace_slug: workspace.slug, id: nota.id)
      rendered = Nokogiri::HTML(response.body).at_css(".notae-checklist-section.is-full-width")
      expect(rendered.at_css(".notae-checklist-notes").text).to include("Production data entered.")

      post template_path
      new_nota = workspace.pages.find_by!(id: response.location.split("/").last)
      expect(new_nota).not_to eq(nota)
      expect(new_nota.blocks.roots.ordered.first.child_blocks.first.content_json).to eq(Block::DEFAULT_CONTENT)
    end

    it "protects the checklist text while allowing notes to be replaced" do
      sign_in owner
      post template_path
      nota = workspace.pages.find_by!(title: "Debug Tech Checklist")
      section = nota.blocks.roots.ordered.first
      block_params = { workspace_slug: workspace.slug, page_id: nota.id, id: section.id }
      original_content = section.content_json

      patch page_block_path(block_params), params: { block: { content_json: notes_doc } }, as: :json
      expect(response).to redirect_to(root_path)
      patch archive_page_block_path(block_params)
      expect(response).to redirect_to(root_path)
      patch reorder_page_block_path(block_params), params: { target_index: 5 }, as: :json
      expect(response).to redirect_to(root_path)
      expect(section.reload.content_json).to eq(original_content)
      expect(section.archived_at).to be_nil
      expect(nota.blocks.roots.ordered.first).to eq(section)
      expect(section.update(content_json: notes_doc)).to be(false)
      expect(section.errors.full_messages).to include("Checklist text is locked.")

      patch archive_page_block_path(block_params.merge(id: section.child_blocks.first.id))
      post page_blocks_path(block_params.except(:id)),
           params: { block: { parent_block_id: section.id, block_type: "paragraph" } },
           headers: { "Accept" => "text/vnd.turbo-stream.html" }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(target="notae_doc_tree_#{section.id}"))
      expect(section.child_blocks.active.count).to eq(1)
    end

    it "retains the section parents when a checklist is saved as a workspace template" do
      sign_in owner
      post template_path
      source = workspace.pages.find_by!(title: "Debug Tech Checklist")

      post save_as_template_page_path(workspace_slug: workspace.slug, id: source.id),
           params: { page_template: { name: "Saved checklist" } }
      template = PageTemplate.find_by!(workspace: workspace, name: "Saved checklist")
      post instantiate_page_template_path(workspace_slug: workspace.slug, id: template.id),
           params: { page_template: { title: "Copied checklist" } }
      copy = workspace.pages.find_by!(title: "Copied checklist")

      expect(copy.blocks.roots.count).to eq(21)
      expect(copy.blocks.roots.ordered.first).to be_checklist_data_section
      expect(copy.blocks.roots.ordered.map { |section| section.child_blocks.size }).to eq([ 1 ] * 21)
    end

    it "applies the template inside a new nota and keeps the existing editor for Data" do
      sign_in owner
      post pages_path(workspace_slug: workspace.slug), params: { page: { title: "Untitled" } }
      follow_redirect!
      nota = workspace.pages.find_by!(title: "Untitled")
      starter = nota.blocks.active.sole
      apply_path = apply_template_page_path(workspace_slug: workspace.slug, id: nota.id)
      document = Nokogiri::HTML(response.body)
      picker = document.at_css(".notae-topbar-actions details.notae-topbar-templates")
      expect(document.at_css("#notae_doc_canvas details.notae-topbar-templates")).to be_nil
      expect(picker.at_css("summary").text).to include("Templates")
      expect(picker.at_css("form")["action"]).to eq(apply_path)

      expect { post apply_path, params: { template: "debug_tech_checklist" } }.not_to change(Page, :count)
      expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: nota.id))
      expect(nota.reload.title).to eq("Debug Tech Checklist")
      expect(starter.reload.parent_block).to eq(nota.blocks.roots.ordered.first)
      expect(nota.blocks.roots.count).to eq(21)
      expect(starter.parent_block).to be_checklist_data_section
      follow_redirect!
      expect(response.body).not_to include("notae-topbar-templates")

      expect { post apply_path, params: { template: "debug_tech_checklist" } }.not_to change(Block, :count)
      expect(flash[:alert]).to eq("Open a blank nota to use this template.")
    end

    it "keeps existing writing when the template is requested for a nota with content" do
      nota = workspace.pages.create!(title: "My notes", created_by: owner)
      note = nota.blocks.create!(workspace: workspace, created_by: owner, block_type: "paragraph", content_json: notes_doc)
      sign_in owner

      expect do
        post apply_template_page_path(workspace_slug: workspace.slug, id: nota.id), params: { template: "debug_tech_checklist" }
      end.not_to change(Block, :count)
      expect(flash[:alert]).to eq("Open a blank nota to use this template.")
      expect(note.reload.content_json).to eq(notes_doc)
    end

    it "requires permission to create a nota" do
      guest = User.create!(email: "checklist-guest@example.com", password: "password123")
      Membership.create!(workspace: workspace, user: guest, role: :guest)
      sign_in guest

      get workspace_path(workspace.slug)
      expect(response.body).not_to include("Nota templates")
      expect { post template_path }.not_to change(Page, :count)
      expect(response).to redirect_to(root_path)
    end
  end

  it "saves a page as template and creates a new page from it" do
    owner = User.create!(email: "page-template-request-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Template requests", slug: "template-requests")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Source page")

    parent_block = Block.create!(
      workspace: workspace,
      page: page,
      created_by: owner,
      block_type: "paragraph",
      content_json: { "type" => "doc", "content" => [ { "type" => "paragraph", "content" => [ { "type" => "text", "text" => "Parent" } ] } ] }
    )
    Block.create!(
      workspace: workspace,
      page: page,
      parent_block: parent_block,
      created_by: owner,
      block_type: "paragraph",
      content_json: { "type" => "doc", "content" => [ { "type" => "paragraph", "content" => [ { "type" => "text", "text" => "Child" } ] } ] }
    )
    sign_in owner

    post save_as_template_page_path(workspace_slug: workspace.slug, id: page.id),
         params: { page_template: { name: "Weekly notes" } }

    template = PageTemplate.find_by!(name: "Weekly notes")
    expect(response).to redirect_to(page_path(workspace_slug: workspace.slug, id: page.id))
    expect(template.snapshot_json["blocks"].size).to eq(2)

    post instantiate_page_template_path(workspace_slug: workspace.slug, id: template.id),
         params: { page_template: { title: "Weekly notes copy" } }

    expect(response).to redirect_to(/\/w\/#{workspace.slug}\/pages\//)

    new_page = Page.order(:created_at).last
    expect(new_page.title).to eq("Weekly notes copy")
    expect(new_page.id).not_to eq(page.id)
    expect(new_page.blocks.active.count).to eq(2)

    new_parent = new_page.blocks.active.find_by(parent_block_id: nil)
    new_child = new_page.blocks.active.find_by(parent_block_id: new_parent.id)
    expect(new_parent).to be_present
    expect(new_child).to be_present
  end

  it "blocks guests and outsiders from template management" do
    owner = User.create!(email: "page-template-policy-owner@example.com", password: "password123")
    guest = User.create!(email: "page-template-policy-guest@example.com", password: "password123")
    outsider = User.create!(email: "page-template-policy-outsider@example.com", password: "password123")
    workspace = Workspace.create!(name: "Template policy requests", slug: "template-policy-requests")
    other_workspace = Workspace.create!(name: "Template policy other", slug: "template-policy-other")
    Membership.create!(workspace: workspace, user: owner, role: :owner)
    Membership.create!(workspace: workspace, user: guest, role: :guest)
    Membership.create!(workspace: other_workspace, user: outsider, role: :owner)
    page = Page.create!(workspace: workspace, created_by: owner, title: "Source")
    template = PageTemplates::CreateFromPageService.call(page: page, created_by: owner, name: "Private template")

    sign_in guest
    post save_as_template_page_path(workspace_slug: workspace.slug, id: page.id),
         params: { page_template: { name: "Guest template" } }
    expect(response).to redirect_to(root_path)
    expect(PageTemplate.find_by(name: "Guest template")).to be_nil

    sign_out guest
    sign_in outsider

    post instantiate_page_template_path(workspace_slug: workspace.slug, id: template.id)

    expect(response).to have_http_status(:not_found)
  end
end
