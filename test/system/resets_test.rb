require "application_system_test_case"

class ResetsSystemTest < ApplicationSystemTestCase
  setup do
    @ereb = create_character(name: "EREB", position: 1, power_k: 750, dungeons_done: Catalog.dungeon_keys)
    @uno = create_character(name: "UNO", position: 2)
    visit root_path
  end

  test "saying no to the question changes nothing" do
    dismiss_confirm { click_button "Reset all" }
    page.refresh # A reset that went through after all would be stored, and announced here.
    assert_selector "##{dom_id(@ereb, :card)} button[aria-pressed=true]", count: 6
    assert_no_selector "#flash"
    assert_equal 6, @ereb.reload.dungeons_done.size
  end

  test "Reset daily clears only the daily ticks, then Reset weekly clears the rest" do
    accept_confirm { click_button "Reset daily" }
    assert_text "Daily dungeons reset for all 2 characters."
    assert_selector "##{dom_id(@ereb, :card)} [data-period=daily] button[aria-pressed=true]", count: 0
    assert_selector "##{dom_id(@ereb, :card)} [data-period=weekly] button[aria-pressed=true]", count: 4

    accept_confirm { click_button "Reset weekly" }
    assert_text "Weekly dungeons reset for all 2 characters."
    assert_selector "##{dom_id(@ereb, :card)} button[aria-pressed=true]", count: 0
    assert_selector "##{dom_id(@ereb, :card)}", text: "750K"
  end
end
