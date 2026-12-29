require "rails_helper"
require "warden/test/helpers"

RSpec.describe "Block options in a short viewport", type: :system do
  include Warden::Test::Helpers

  after { Warden.test_reset! }

  it "keeps the first and last actions reachable above the page chrome" do
    driven_by :selenium, using: :headless_chrome do |options|
      options.add_argument("--enable-unsafe-swiftshader")
    end
    user = User.create!(email: "block-menu@example.com", password: "password123")
    workspace = Workspace.create!(name: "Options", slug: "block-menu")
    Membership.create!(workspace:, user:, role: :owner)
    nota = workspace.pages.create!(title: "Options", created_by: user)
    login_as user, scope: :user

    [ [ 320, 480 ], [ 1200, 560 ] ].each do |width, height|
      page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width:, height:, deviceScaleFactor: 1, mobile: width == 320)
      visit page_path(workspace_slug: workspace.slug, id: nota)
      trigger = find(".notae-block-menu-trigger", match: :first, visible: :all)
      trigger.execute_script("this.scrollIntoView({ block: 'center' })")
      trigger.send_keys(:enter)
      panel = find(".notae-block-menu[open][data-lazy-panel-loaded-value=true] .notae-block-menu-panel")
      scroller = panel.find(".notae-menu-scroll")
      expect(panel.evaluate_script("this.getBoundingClientRect().bottom")).to be <= height - 8
      expect(panel.evaluate_script("this.getBoundingClientRect().right")).to be <= width - 8
      expect(panel.evaluate_script("this.getBoundingClientRect().top")).to be >= 8
      expect(scroller.evaluate_script("this.scrollHeight")).to be > scroller.evaluate_script("this.clientHeight")
      buttons = scroller.all("button.notae-block-menu-item")
      [ [ "this.scrollHeight", buttons.last ], [ "0", buttons.first ] ].each do |offset, item|
        scroller.execute_script("this.scrollTop = #{offset}")
        expect(item.evaluate_script(<<~JS)).to be(true)
          (() => {
            const box = this.getBoundingClientRect()
            return this.contains(document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2))
          })()
        JS
      end
      scroller.execute_script("this.scrollTop = this.scrollHeight")
      page.driver.browser.action.send_keys(:escape).perform
      expect(page).to have_no_css(".notae-block-menu[open]")
      expect(trigger.evaluate_script("this === document.activeElement")).to be(true)
      trigger.send_keys(:enter)
      expect(page).to have_css(".notae-block-menu-panel:popover-open")
      expect(scroller.evaluate_script("this.scrollTop")).to eq(0)
    end
    find(".notae-block-menu-item", text: "Heading 1").click
    expect(page).to have_no_css(".notae-block-menu[open]")
    expect(nota.blocks.reload.first.block_type).to eq("heading_1")
  end
end
