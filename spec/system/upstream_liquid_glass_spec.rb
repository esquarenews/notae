require "rails_helper"
require "capybara/rspec"
require "warden/test/helpers"

RSpec.describe "Upstream Liquid Glass components", type: :system do
  include Warden::Test::Helpers

  let(:user) { User.create!(email: "upstream-glass@example.com", password: "password123", auto_time_zone: false) }
  let(:workspace) { Workspace.create!(name: "Editorial", slug: "upstream-glass") }

  before do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ] do |options|
      options.add_argument("--enable-unsafe-swiftshader")
    end
    Membership.create!(user:, workspace:, role: :owner)
    login_as user, scope: :user
  end

  after { Warden.test_reset! }

  it "renders the WebGL toolbar and connects the slider and switch to Rails preferences" do
    visit workspace_preferences_path(workspace_slug: workspace.slug)
    expect(page).to have_css(".notae-topbar[data-glass-ready] > canvas", wait: 15)
    expect(page).to have_css('[data-notae-glass-active="range"] canvas', wait: 12)

    toggle = find('.notae-upstream-switch [role="switch"][aria-checked="false"]', match: :first)
    toggle.send_keys(:space)
    expect(page).to have_css('#settings_flash_messages [role="status"]', text: "Preferences updated.", visible: :all, wait: 8)
    expect(user.reload.reduce_ai_loader_motion).to be(true)

    slider = find('.notae-upstream-range input[type="range"]', visible: :all)
    slider.send_keys(:end)
    expect(page).to have_css(".notae-glass-preference output", text: "100%")
    expect(user.reload.glass_intensity).to eq(55)
    within(".notae-glass-preference") { click_button "Save" }
    expect(page).to have_css('body[style^="--notae-glass-intensity: 100"]')
    expect(user.reload.glass_intensity).to eq(100)

    expect(page).to have_css('[data-notae-glass-active="range"] canvas', wait: 12)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [
      { name: "prefers-reduced-transparency", value: "reduce" }
    ])
    expect(page).to have_field("Glass intensity", with: "100")
    expect(page).to have_no_css(".notae-topbar[data-glass-ready]")
  end

  it "uses the upstream tabs and date buttons at phone width" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 320, height: 844,
      deviceScaleFactor: 1, mobile: true)
    visit kalendarium_path(workspace_slug: workspace.slug, view: "month", date: "2026-06-02")

    tabs = find('[data-notae-glass-active="segments"] [role="radiogroup"]', wait: 10)
    expect(tabs).to have_css('[role="radio"][aria-checked="true"]', text: "Month")
    date_group = find('[data-notae-glass-active="button-group"] [role="toolbar"]')
    expect(date_group.evaluate_script("this.getBoundingClientRect().right")).to be <= 320
    expect(date_group).to have_css('a[aria-label="Next calendar period"][href]')
    tabs.find('[role="radio"]', text: "Week", exact_text: true).send_keys(:space)
    expect(page).to have_css('.notae-upstream-segments [role="radio"][aria-checked="true"]', text: "Week", wait: 8)
  end

  it "keeps the Nota toolbar in place when its menus open" do
    nota = workspace.pages.create!(title: "Untitled", created_by: user)
    visit page_path(workspace_slug: workspace.slug, id: nota)
    topbar = find(".notae-topbar[data-glass-ready]", wait: 15)
    expect(topbar).to have_css('[data-notae-glass-active="menu"]')
    initial_bounds = topbar.evaluate_script("this.getBoundingClientRect().toJSON()")

    {
      "Actions" => "actions",
      "Options" => "options",
      "Page comments" => "comments"
    }.each do |label, menu|
      trigger = topbar.find(%(summary[aria-label="#{label}"]))
      trigger.click
      expect(topbar).to have_css(".notae-#{menu}-menu[open] .notae-#{menu}-panel[data-glass-ready] > canvas", wait: 10)
      expect(topbar.evaluate_script("this.getBoundingClientRect().toJSON()")).to eq(initial_bounds)
      trigger.click
      expect(topbar).to have_no_css(".notae-#{menu}-menu[open]")
      expect(topbar.evaluate_script("this.getBoundingClientRect().toJSON()")).to eq(initial_bounds)
    end
  end

  it "tracks the scrolling page behind the toolbar and an open Templates menu" do
    user.update!(theme_preference: "light", glass_intensity: 100)
    nota = workspace.pages.create!(title: "Untitled", created_by: user)
    visit page_path(workspace_slug: workspace.slug, id: nota)
    expect(page).to have_css(".notae-topbar[data-glass-ready] > canvas")
    find('[data-notae-glass-active="menu"] button', text: "Templates").send_keys(:enter)
    expect(page).to have_css(".notae-upstream-menu[data-glass-popup] > canvas")

    colors = page.evaluate_async_script(<<~JS)
      const done = arguments[arguments.length - 1];
      const scroller = document.getElementById("workspace-content");
      const bands = document.createElement("div");
      const bandHeight = 250;
      for (let index = 0; index < 8; index++) {
        const band = document.createElement("div");
        band.style.height = bandHeight + "px";
        band.style.backgroundColor = index % 2 === 0 ? "#e81515" : "#1515e8";
        bands.append(band);
      }
      scroller.prepend(bands);

      const toolbar = document.querySelector(".notae-topbar");
      const menu = document.querySelector(".notae-upstream-menu[data-glass-popup]");
      const regions = [toolbar, menu].map(surface => {
        const rect = surface.getBoundingClientRect();
        const canvas = surface.querySelector(":scope > canvas");
        return { canvas, x: rect.left + rect.width / 2, y: rect.top + rect.height / 2 };
      });
      const firstBand = bands.getBoundingClientRect().top - regions[0].y + bandHeight / 2;
      const nextFrame = () => new Promise(resolve => requestAnimationFrame(resolve));
      const sample = ({ canvas, x, y }) => {
        const bounds = canvas.getBoundingClientRect();
        const pixelX = (x - bounds.left) * canvas.width / bounds.width;
        const pixelY = (y - bounds.top) * canvas.height / bounds.height;
        const [red, , blue] = canvas.getContext("2d").getImageData(pixelX, pixelY, 1, 1).data;
        return red > blue ? "red" : "blue";
      };

      (async () => {
        const colors = [];
        for (let index = 0; index < 5; index++) {
          scroller.scrollTop = firstBand + bandHeight * index;
          await nextFrame();
          await nextFrame();
          colors.push(regions.map(sample));
        }
        done(colors);
      })().catch(error => done({error: String(error)}));
    JS

    expect(colors).to eq([ %w[red red], %w[blue blue], %w[red red], %w[blue blue], %w[red red] ])
  end

  it "paints glass behind the compact calendar without an opaque frame covering it" do
    user.update!(theme_preference: "dark")
    visit workspace_path(workspace.slug)
    bar = find(".notae-shell-status-bar")
    clock = bar.find(".notae-shell-status-bar-clock-button")
    clock.double_click

    expect(bar).to have_css(".notae-shell-status-bar-calendar")
    expect(page).to have_css(".notae-shell-status-bar[data-glass-ready] > canvas", wait: 15)
    calendar = bar.find("iframe[title='Kalendārium quick calendar']")
    expect(calendar.evaluate_script("getComputedStyle(this).backgroundColor")).to eq("rgba(0, 0, 0, 0)")
    within_frame(calendar) do
      expect(page).to have_text("Quick calendar")
      expect(find("html").evaluate_script("getComputedStyle(this).colorScheme")).to eq("dark")
      widget = find(".notae-content-kalendarium-widget")
      backgrounds = widget.evaluate_script(<<~JS)
        (() => {
          const colors = [];
          for (let node = this; node; node = node.parentElement) {
            colors.push(getComputedStyle(node).backgroundColor);
          }
          return colors;
        })()
      JS
      expect(backgrounds).to all(eq("rgba(0, 0, 0, 0)"))
    end

    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [
      { name: "prefers-reduced-transparency", value: "reduce" }
    ])
    expect(page).to have_no_css(".notae-shell-status-bar[data-glass-ready]")
    expect(bar).to have_css(".notae-shell-status-bar-calendar")
    clock.double_click
    expect(bar).to have_no_css(".notae-shell-status-bar-calendar")
  end

  it "keeps the glass anchored while a lazy Grid menu scrolls" do
    grid = workspace.databases.create!(name: "Publishing")
    visit database_path(workspace_slug: workspace.slug, id: grid)

    trigger = find('.notae-db-settings-menu summary[aria-label="View settings"]')
    trigger.send_keys(:enter)
    panel = find('.notae-db-settings-menu[data-lazy-panel-loaded-value="true"] .notae-db-settings-panel[data-glass-ready]', wait: 15)
    canvas = panel.find(":scope > canvas")
    scroller = panel.find(".notae-menu-scroll")
    panel.execute_script('this.style.maxHeight = "120px"')
    initial_top = canvas.evaluate_script("this.getBoundingClientRect().top")
    scroller.execute_script("this.scrollTop = this.scrollHeight")
    expect(scroller.evaluate_script("this.scrollTop")).to be > 0
    expect(canvas.evaluate_script("this.getBoundingClientRect().top")).to eq(initial_top)

    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [
      { name: "prefers-reduced-transparency", value: "reduce" }
    ])
    expect(page).to have_no_css(".notae-db-settings-panel[data-glass-ready]")
    expect(panel).to have_css("[data-grid-settings-section]")
    trigger.send_keys(:enter)
    expect(page).to have_no_css(".notae-db-settings-menu[open]")
  end

  it "creates a Debug Tech Checklist from the upstream Templates dropdown" do
    nota = workspace.pages.create!(title: "Untitled", created_by: user)
    visit page_path(workspace_slug: workspace.slug, id: nota)

    topbar = find(".notae-topbar[data-glass-ready]", wait: 15)
    templates = topbar.find('[data-notae-glass-active="menu"] button', text: "Templates", wait: 10)
    initial_bounds = topbar.evaluate_script("this.getBoundingClientRect().toJSON()")
    templates.send_keys(:enter)
    checklist = find('[role="menuitem"]', text: "Debug Tech Checklist")
    expect(checklist.evaluate_script("getComputedStyle(this.closest('[data-glass-popup]')).backgroundColor")).to eq("rgba(0, 0, 0, 0)")
    expect(topbar.evaluate_script("this.getBoundingClientRect().toJSON()")).to eq(initial_bounds)
    checklist.send_keys(:enter)
    expect(page).to have_text("HCO PL 23 AUG 79R, Iss II, rev 24 Jun 88, DEBUG TECH CHECKLIST")
    expect(nota.reload.title).to eq("Debug Tech Checklist")
  end
end
