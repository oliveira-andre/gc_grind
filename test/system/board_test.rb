require "application_system_test_case"

class BoardSystemTest < ApplicationSystemTestCase
  setup do
    @ereb = create_character(name: "EREB", position: 1, dungeons_done: %w[ calnat ])
    @uno = create_character(name: "UNO", position: 2, dungeons_done: Catalog.dungeon_keys)
    @mari = create_character(name: "MARI", position: 3)
    visit root_path
  end

  test "typing part of a name narrows the cards, ignoring case and stray spaces" do
    fill_in "Search character", with: "  eRe "
    assert_selector "[data-board-target=card]", count: 1
    assert_selector "[data-board-target=card]", text: "EREB"
  end

  test "no match says so, and clearing brings every card back" do
    fill_in "Search character", with: "zzz"
    assert_no_selector "[data-board-target=card]"
    assert_text "No characters match"
    fill_in "Search character", with: ""
    assert_selector "[data-board-target=card]", count: 3
    assert_no_text "No characters match"
  end

  test "Esc clears the search" do
    fill_in "Search character", with: "mari"
    assert_selector "[data-board-target=card]", count: 1
    find_field("Search character").send_keys(:escape)
    assert_selector "[data-board-target=card]", count: 3
    assert_field "Search character", with: ""
  end

  test "With dungeons left hides characters that are done, and combines with the search" do
    check "With dungeons left"
    assert_selector "[data-board-target=card]", count: 2
    assert_no_selector "[data-board-target=card]", text: "UNO"
    fill_in "Search character", with: "un"
    assert_no_selector "[data-board-target=card]"
  end

  test "ticking a dungeon keeps the search in place" do
    fill_in "Search character", with: "ere"
    within("##{dom_id(@ereb, :card)}") { click_button "TOD" }
    assert_selector "##{dom_id(@ereb, :card)} button[aria-pressed=true]", text: "TOD"
    assert_selector "##{dom_id(@ereb, :card)} [data-period=daily]", text: "0 left"
    assert_field "Search character", with: "ere"
    assert_selector "[data-board-target=card]", count: 1
    assert @ereb.reload.dungeon_done?("tod")
  end

  test "a failed request shows the save-failure banner" do
    assert_no_selector "#save-error"
    page.execute_script("document.dispatchEvent(new CustomEvent('turbo:fetch-request-error', { bubbles: true }))")
    assert_selector "#save-error", text: "Could not save"
  end

  test "a failed request that could not have been a save shows no banner" do
    page.execute_script(<<~JS)
      document.dispatchEvent(new CustomEvent('turbo:fetch-request-error', { bubbles: true, detail: { request: { isSafe: true } } }))
    JS
    assert_no_selector "#save-error", wait: 0
  end
end
