require "test_helper"

# The app's icon is app/assets/images/icon.png. bin/icons cuts the files in public/ from it, one for each place that
# shows it: a browser tab, a phone's home screen, an installed app, the preview of a link in another app.
class AppIconTest < ActionDispatch::IntegrationTest
  SAFARI_9 = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_11_1) AppleWebKit/601.2.4 (KHTML, like Gecko) " \
             "Version/9.0.1 Safari/601.2.4"
  # What Messages on an iPhone or a Mac calls itself when it fetches a page to preview a link to it.
  MESSAGES_PREVIEW = "#{SAFARI_9} facebookexternalhit/1.1 Facebot Twitterbot/1.0"

  # Whoever has no profile yet lands on the login screen, and so does an app that follows a link to the board.
  setup { log_out }

  test "a page names the icon for a browser tab, a phone's home screen and an installed app" do
    get new_session_path

    assert_select "link[rel=icon]", 2
    assert_select "link[rel=icon][href='/favicon.ico']", 1
    assert_select "link[rel=icon][type='image/png'][href='/icon-192.png']", 1
    assert_select "link[rel='apple-touch-icon'][href='/apple-touch-icon.png']", 1
    assert_select "link[rel=manifest][href='/manifest.json']", 1
    assert_select "meta[name='apple-mobile-web-app-title'][content='GC Grind']", 1
  end

  test "a page gives the preview of a link the app's name and its icon, at an address that works from anywhere" do
    get new_session_path

    assert_select "meta[property='og:title'][content='GC Grind']", 1
    assert_select "meta[property='og:image'][content='http://www.example.com/icon-maskable-512.png']", 1
  end

  test "every icon a page names is served" do
    get new_session_path
    named = css_select("link[rel=icon], link[rel='apple-touch-icon']").map { |link| link["href"] }
    named << URI(css_select("meta[property='og:image']").first["content"]).path

    assert_equal 4, named.size
    named.each do |address|
      get address
      assert_response :success, address
    end
  end

  test "the icon is at the address asked for by whatever does not read the page first" do
    get "/favicon.ico"

    assert_response :success
  end

  test "the manifest is served without a profile, and each of its icons is the size it says" do
    get pwa_manifest_path(format: :json)

    assert_response :success
    manifest = response.parsed_body
    assert_equal "GC Grind", manifest["name"]
    assert_equal %w[ 192x192 512x512 512x512 ], manifest["icons"].map { |icon| icon["sizes"] }
    assert_equal 1, manifest["icons"].count { |icon| icon["purpose"] == "maskable" }
    manifest["icons"].each do |icon|
      assert_equal icon["sizes"], png_header(icon["src"]).first(2).join("x"), icon["src"]
    end
  end

  # An iPhone paints black whatever part of a home-screen icon is see-through, and a phone that cuts its own shape
  # out of the icon needs something to cut all the way to the edge.
  test "the icons a phone puts on its home screen have no see-through part" do
    %w[ /apple-touch-icon.png /icon-maskable-512.png ].each do |address|
      *, colour_type = png_header(address)

      assert_equal 2, colour_type, "#{address} should be plain RGB, with no alpha"
    end
  end

  test "an app that fetches a page to preview a link is not turned away as an old browser" do
    get new_session_path, headers: { "User-Agent" => MESSAGES_PREVIEW }

    assert_response :success
    assert_select "meta[property='og:image']", 1
  end

  test "an old browser is still turned away" do
    get new_session_path, headers: { "User-Agent" => SAFARI_9 }

    assert_response :not_acceptable
  end

  private
    # Width, height and colour type, as the first chunk of a PNG file states them.
    def png_header(address)
      header = File.binread(Rails.public_path.join(address.delete_prefix("/")), 26)
      [ *header[16, 8].unpack("NN"), header.getbyte(25) ]
    end
end
