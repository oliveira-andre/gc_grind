require "test_helper"

class ResetsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @ereb = create_character(name: "EREB", position: 1, power_k: 750, dungeons_done: Catalog.dungeon_keys)
    @uno = create_character(name: "UNO", position: 2)
  end

  test "each scope resets its dungeons and returns to the board saying so" do
    { "daily" => [ "Daily dungeons reset for all 2 characters.", %w[ abissal ilusoes void_123 void_4 ] ],
      "weekly" => [ "Weekly dungeons reset for all 2 characters.", %w[ calnat tod ] ],
      "all" => [ "All dungeons reset for all 2 characters.", [] ] }.each do |scope, (notice, left_done)|
      @ereb.update!(dungeons_done: Catalog.dungeon_keys)
      post resets_path(scope: scope)
      assert_redirected_to root_path
      follow_redirect!
      assert_select "#flash", text: notice
      assert_equal left_done, @ereb.reload.dungeons_done.sort
      assert_equal 750, @ereb.power_k
    end
  end

  test "an unknown or missing scope is refused and nothing changes" do
    post resets_path(scope: "everything")
    assert_response :unprocessable_content
    post resets_path
    assert_response :unprocessable_content
    assert_equal Catalog.dungeon_keys.sort, @ereb.reload.dungeons_done.sort
  end

  test "the board has the three buttons, each asking first and naming what it clears" do
    get root_path
    { "daily" => [ "Reset daily", "1d", "Reset the daily dungeons (TOD, Calnat) for all 2 characters? " \
                                         "Weekly dungeons, power, gear and props are not affected." ],
      "weekly" => [ "Reset weekly", "1w", "Reset the weekly dungeons (Abissal, Ilusões, Void 1/2/3, Void 4) for all 2 characters? " \
                                           "Daily dungeons, power, gear and props are not affected." ],
      "all" => [ "Reset all", "", "Reset all daily and weekly dungeons for all 2 characters? " \
                                   "Power, gear and props are not affected." ] }.each do |scope, (name, shown, question)|
      assert_select "form[action=?][data-turbo-confirm=?] button[aria-label=?][title=?]",
                    resets_path(scope: scope), question, name, name do |buttons|
        assert_select "svg[aria-hidden=true]", 1, "#{name} shows the reset icon"
        assert_equal shown, buttons.first.text.strip, "#{name} shows its span beside the icon"
      end
    end
  end
end
