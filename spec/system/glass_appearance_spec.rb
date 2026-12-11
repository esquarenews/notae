require "rails_helper"
require "capybara/rspec"
require "warden/test/helpers"

RSpec.describe "Glass appearance", type: :system do
  include Warden::Test::Helpers

  after { Warden.test_reset! }

  it "previews a keyboard adjustment and saves the intensity without WebGL" do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ] do |options|
      options.add_argument("--disable-webgl")
    end
    user = User.create!(email: "glass-appearance@example.com", password: "password123", auto_time_zone: false)
    workspace = Workspace.create!(name: "Studio", slug: "appearance-studio")
    Membership.create!(workspace:, user:, role: :owner)
    login_as user, scope: :user

    visit workspace_preferences_path(workspace_slug: workspace.slug)
    expect(page).to have_css(".notae-shell:not(.is-layout-hydrating)")
    slider = find_field("Glass intensity")
    default_filter = find(".notae-topbar").evaluate_script("getComputedStyle(this).backdropFilter")
    expect(default_filter).to include("blur(13.2px)")

    slider.send_keys(:home)
    expect(page).to have_css('input[type="range"][aria-valuetext="0%"]')
    expect(find(".notae-topbar").evaluate_script("getComputedStyle(this).backdropFilter")).to include("blur(0px)")
    expect(user.reload.glass_intensity).to eq(55)

    within(".notae-glass-preference") { click_button "Save" }
    expect(page).to have_text("Preferences updated.")
    expect(page).to have_field("Glass intensity", with: "0")
    expect(user.reload.glass_intensity).to eq(0)

    find_field("Glass intensity").send_keys(:end)
    expect(page).to have_css('input[type="range"][aria-valuetext="100%"]')
    find(".notae-topbar-actions").click_link "Close"
    expect(page).to have_css('body[style="--notae-glass-intensity: 0"]')
    expect(find(".notae-topbar").evaluate_script("getComputedStyle(this).backdropFilter")).to include("blur(0px)")
  end

  %w[light dark].each do |theme|
    it "keeps #{theme} workspace surfaces neutral as the toolbar becomes translucent" do
      driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ]
      user = User.create!(email: "glass-#{theme}@example.com", password: "password123",
        theme_preference: theme, glass_intensity: 0, auto_time_zone: false)
      workspace = Workspace.create!(name: "Studio", slug: "appearance-studio")
      Membership.create!(workspace:, user:, role: :owner)
      login_as user, scope: :user

      visit workspace_preferences_path(workspace_slug: workspace.slug)
      expect(page).to have_css(".notae-shell:not(.is-layout-hydrating)")
      sample_surfaces = <<~JS
        (() => {
          const context = document.createElement('canvas').getContext('2d', { willReadFrequently: true });
          return ['body', '.notae-sidebar', '.notae-settings-content', '.notae-topbar'].map(selector => {
            const surface = getComputedStyle(document.querySelector(selector));
            context.clearRect(0, 0, 1, 1);
            context.fillStyle = surface.backgroundColor;
            context.fillRect(0, 0, 1, 1);
            return [...context.getImageData(0, 0, 1, 1).data];
          });
        })()
      JS
      without_glass = page.evaluate_script(sample_surfaces)

      find_field("Glass intensity").send_keys(:end)
      expect(page).to have_css('input[type="range"][aria-valuetext="100%"]')
      with_glass = page.evaluate_script(sample_surfaces)

      expect(with_glass.first(3)).to eq(without_glass.first(3))
      expect(without_glass.map(&:last)).to all(eq(255))
      expect(with_glass.last.last).to be_between(1, 254)
      expect(with_glass.map { |channels| channels.first(3).minmax.then { |low, high| high - low } }).to all(be <= 8)
    end
  end
end
