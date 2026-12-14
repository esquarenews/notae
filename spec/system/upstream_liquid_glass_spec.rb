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

  it "uses a labelled glass select with keyboard navigation and one dismissible settings toast" do
    visit workspace_preferences_path(workspace_slug: workspace.slug)
    week = find("form:has(#user_start_week_preference) .notae-upstream-select [role=combobox]", wait: 12)
    expect(week.native.accessible_name).to include("Start week on")
    week.send_keys(:enter)
    expect(page).to have_css('[data-glass-popup] [role=option][aria-selected="true"]', text: "Monday")
    expect(page).to have_css('[data-glass-popup] > canvas')
    page.driver.browser.action.send_keys(:escape).perform
    expect(week.evaluate_script("this === document.activeElement")).to be(true)
    expect(user.reload.start_week_on_monday).to be(true)
    week.send_keys(:enter)
    expect(page).to have_css("[role=listbox] [role=option]", text: "Sunday")
    page.driver.browser.action.send_keys(:end, :enter).perform
    expect(page).to have_css('.notae-toaster [data-glass-toast][data-type=success]', text: "Preferences updated.")
    expect(user.reload.start_week_on_monday).to be(false)
    expect(week).to have_text("Sunday")
    expect(page).to have_no_css("#settings_flash_messages .notae-flash")
    expect(page).to have_css(".notae-toaster [data-glass-ready] > canvas")
    toast = find("[data-glass-toast]")
    toast.hover
    toast.find('button[aria-label="Close"]').click
    expect(page).to have_no_css("[data-glass-toast]")
  end

  it "confirms persisted title edits without moving focus or replaying on back" do
    nota = workspace.pages.create!(title: "Editorial", created_by: user)
    visit page_path(workspace_slug: workspace.slug, id: nota)
    title = find('textarea[aria-label="Page title"]')
    title.set("Editorial update")
    expect(page).to have_css(".notae-toaster [data-glass-toast]", text: "Page saved", count: 1)
    expect(nota.reload.title).to eq("Editorial update")
    expect(title.evaluate_script("this === document.activeElement")).to be(true)
    title.set("Editorial updated")
    title.send_keys(:enter)
    expect(page).to have_css('[data-page-title-target="status"]', text: "Saved", visible: :all)
    expect(nota.reload.title).to eq("Editorial updated")
    expect(page).to have_css("[data-glass-toast]", count: 1)
    visit workspace_preferences_path(workspace_slug: workspace.slug)
    page.go_back
    expect(find('textarea[aria-label="Page title"]').value).to eq("Editorial updated")
    expect(page).to have_no_css("[data-glass-toast]")
  end

  it "keeps the picker and stacked notices usable in dark mode at phone width" do
    user.update!(theme_preference: "dark")
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 320, height: 740,
      deviceScaleFactor: 1, mobile: true)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [
      { name: "prefers-reduced-motion", value: "reduce" }
    ])
    visit workspace_preferences_path(workspace_slug: workspace.slug)
    theme = find('form:has(#user_theme_preference) .notae-upstream-select [role=combobox]', wait: 10)
    theme.click
    picker = find('[data-glass-popup] [role=listbox]')
    expect(picker.evaluate_script("this.getBoundingClientRect().right")).to be <= 320
    expect(picker.find("[role=option]", text: "Dark").evaluate_script("this.offsetHeight")).to be >= 44
    page.driver.browser.action.send_keys(:escape).perform
    expect(page).to have_no_css("[role=listbox]")

    page.execute_script(<<~JS)
      document.getElementById("settings_flash_messages").innerHTML =
        '<div data-glass-toast-target="stack"><p role="alert">Could not save</p><p role="status">File imported</p></div>'
    JS
    expect(page).to have_css(".notae-toaster [data-glass-toast]", count: 2, visible: :all)
    front = find("[data-glass-toast][data-front][data-type=error]", text: "Could not save")
    expect(front.evaluate_script("this.getBoundingClientRect().right")).to be <= 320
    front.click
    expect(page).to have_css(".notae-toaster[data-listed]", text: "File imported")
    within(".notae-toaster") { click_button "Clear" }
    expect(page).to have_no_css("[data-glass-toast]")
  end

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

  it "keeps long titles and Templates inside the toolbar with both rails open" do
    nota = workspace.pages.create!(title: "Editorial planning and creative direction for the next quarter", created_by: user)
    visit page_path(workspace_slug: workspace.slug, id: nota)
    toolbar = find(".notae-topbar[data-glass-ready]", wait: 12)
    title = toolbar.find(".notae-topbar-title > span:nth-child(2)")
    templates = toolbar.find('[data-notae-glass-active="menu"] button', text: "Templates")
    expect(templates.evaluate_script("this.getBoundingClientRect().right")).to be < toolbar.evaluate_script("this.getBoundingClientRect().right - 6")
    expect(title.evaluate_script("this.getBoundingClientRect().right")).to be <= toolbar.find(".notae-topbar-actions").evaluate_script("this.getBoundingClientRect().left")
    expect(title.evaluate_script("getComputedStyle(this).textOverflow")).to eq("ellipsis")
    expect(toolbar.evaluate_script("this.offsetHeight")).to be <= 72
    trigger = toolbar.find('summary[aria-label="Actions"]')
    trigger.send_keys(:enter)
    previews = toolbar.all(".notae-actions-font-preview", count: 3)
    expect(previews.map { |sample| sample.evaluate_script("getComputedStyle(this).fontFamily") }.uniq.size).to eq(3)
    toolbar.find(".notae-actions-search").send_keys(:escape)
    expect(toolbar).to have_no_css(".notae-actions-menu[open]")
    expect(trigger.evaluate_script("this === document.activeElement")).to be(true)
  end

  it "uses the full phone menu width and keeps triggers reachable in both rendering modes" do
    nota = workspace.pages.create!(title: "Editorial planning and creative direction", created_by: user)
    [ 390, 320 ].each do |width|
      page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width:, height: 740, deviceScaleFactor: 1, mobile: true)
      page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [
        { name: "prefers-reduced-transparency", value: width == 320 ? "reduce" : "no-preference" }
      ])
      visit page_path(workspace_slug: workspace.slug, id: nota)
      toolbar = find(".notae-shell.is-mobile-viewport .notae-topbar")
      expect(toolbar.find(".notae-topbar-name").evaluate_script("getComputedStyle(this).whiteSpace")).to eq("nowrap")
      templates = toolbar.find(width == 320 ? ".notae-topbar-templates summary" : '[data-notae-glass-active="menu"] button')
      expect(templates.evaluate_script("this.getBoundingClientRect().right")).to be < width - 10
      %w[actions options].each do |kind|
        trigger = toolbar.find(".notae-#{kind}-menu > summary")
        trigger.click
        panel = toolbar.find(".notae-#{kind}-panel.is-mobile-drilldown")
        item = panel.find(".notae-#{kind}-mobile-nav-button", match: :first)
        expect(panel.evaluate_script("this.getBoundingClientRect().top")).to be > trigger.evaluate_script("this.getBoundingClientRect().bottom")
        expect(item.evaluate_script("this.offsetWidth")).to be > width * 0.8
        item.click
        back = panel.find(".notae-#{kind}-mobile-back")
        back.click
        trigger.click
        expect(toolbar).to have_no_css(".notae-#{kind}-menu[open]")
      end
    end
  end

  it "keeps Grid settings clear of the viewport edges and the clock on covered Grids" do
    grid = workspace.databases.create!(name: "Publishing", cover_preset_key: "vector-harbor-shapes")
    14.times { |index| grid.db_rows.create!(workspace:, title: "Story #{index}") }
    visit database_path(workspace_slug: workspace.slug, id: grid)
    trigger = find('.notae-db-settings-menu summary[aria-label="View settings"]')
    trigger.send_keys(:enter)
    panel = find('.notae-db-settings-menu[data-lazy-panel-loaded-value="true"] .notae-db-settings-panel')
    expect(panel.evaluate_script("this.getBoundingClientRect().bottom")).to be < page.evaluate_script("innerHeight - 8")
    expect(panel.evaluate_script("this.getBoundingClientRect().top")).to be > find(".notae-topbar").evaluate_script("this.getBoundingClientRect().bottom")
    expect(panel.evaluate_script("this.getBoundingClientRect().bottom")).to be < trigger.evaluate_script("this.getBoundingClientRect().top")
    trigger.send_keys(:escape)
    expect(page).to have_no_css(".notae-db-settings-menu[open]")
    expect(trigger.evaluate_script("this === document.activeElement")).to be(true)

    find("#workspace-content").execute_script("this.scrollTop = 360")
    trigger.click
    expect(page).to have_css(".notae-db-settings-menu[open] .notae-db-settings-panel:not(.opens-up)")
    expect(panel.evaluate_script("this.getBoundingClientRect().top")).to be > trigger.evaluate_script("this.getBoundingClientRect().bottom")
    expect(panel.evaluate_script("this.getBoundingClientRect().bottom")).to be < page.evaluate_script("innerHeight - 8")
    panel.find(".notae-menu-scroll").execute_script("this.scrollTop = this.scrollHeight")
    expect(panel.evaluate_script(<<~JS)).to be(true)
      (() => {
        const rect = this.getBoundingClientRect()
        return this.contains(document.elementFromPoint(rect.right - 40, rect.bottom - 24))
      })()
    JS
    find(".notae-topbar-name").click
    expect(page).to have_no_css(".notae-db-settings-menu[open]")
  end

  it "keeps the toolbar above the Grid cover with Templates and Views open" do
    grid = workspace.databases.create!(name: "Editorial calendar", cover_preset_key: "vector-harbor-shapes")
    [ 1440, 320 ].each do |width|
      page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width:, height: 844, deviceScaleFactor: 1, mobile: width == 320)
      visit database_path(workspace_slug: workspace.slug, id: grid)
      cover = find(".notae-page-cover-controls")
      expect(cover.evaluate_script("this.getBoundingClientRect().top")).to be > find(".notae-topbar").evaluate_script("this.getBoundingClientRect().bottom")
      cover.find("summary", text: "Change").click
      expect(cover).to have_css(".notae-cover-picker[open]")
      cover.find("summary", text: "Change").click
      buttons = all("summary.notae-db-template-button", count: 2)
      expect(buttons.map { |button| button.evaluate_script("Math.round(this.getBoundingClientRect().y)") }.uniq.size).to eq(1)
      buttons.each do |button|
        button.click
        panel = find(".notae-db-split-view-menu[open] .notae-db-split-view-panel")
        expect(panel.evaluate_script("this.getBoundingClientRect().left")).to be >= 0
        expect(panel.evaluate_script("this.getBoundingClientRect().right")).to be <= width
        expect(find(".notae-topbar").evaluate_script(<<~JS)).to be(true)
          (() => {
            const rect = this.getBoundingClientRect()
            return this.contains(document.elementFromPoint(rect.x + rect.width / 2, rect.y + rect.height / 2))
          })()
        JS
        button.send_keys(:escape)
        expect(page).to have_no_css(".notae-db-split-view-menu[open]")
      end
    end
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
      views = widget.all('.notae-upstream-segments [role="radio"]', count: 5, wait: 10)
      expect(views.map { |view| view.evaluate_script("this.offsetTop") }.uniq.size).to eq(1)
      expect(views.all? { |view| view.evaluate_script("this.scrollWidth <= this.clientWidth") }).to be(true)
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
      expect(widget).to have_no_css(".notae-kalendarium-draft-preview", visible: :all)
      click_button "Add event"
      expect(widget).to have_css(".notae-kalendarium-draft-preview", count: 1, visible: :all)
      find('[placeholder="Event title"]').send_keys(:escape)
      expect(widget).to have_no_css(".notae-kalendarium-event-modal[open]")
      expect(widget).to have_no_css(".notae-kalendarium-draft-preview", visible: :all)
    end

    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [
      { name: "prefers-reduced-transparency", value: "reduce" }
    ])
    expect(page).to have_no_css(".notae-shell-status-bar[data-glass-ready]")
    expect(bar).to have_css(".notae-shell-status-bar-calendar")
    clock.double_click
    expect(bar).to have_no_css(".notae-shell-status-bar-calendar")
    expect(bar.evaluate_script("this.offsetWidth")).to be < 260
    clock.send_keys(:space)
    expect(bar).to have_css(".notae-shell-status-bar-calendar")
    clock.send_keys(:escape)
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
