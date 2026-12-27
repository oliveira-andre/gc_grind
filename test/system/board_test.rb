require "application_system_test_case"

class BoardSystemTest < ApplicationSystemTestCase
  setup do
    @ereb = create_character(name: "EREB", position: 1, dungeons_done: %w[ calnat ])
    @uno = create_character(name: "UNO", position: 2, dungeons_done: Catalog.dungeon_keys)
    @mari = create_character(name: "MARI", position: 3)
    visit root_path
  end

  test "a card's button opens that character's page, where gear and props are ticked" do
    within("##{dom_id(@mari, :card)}") { click_link "Edit gear, props and power" }
    assert_selector "h1", text: "MARI"
    click_button "Elmo: Ataque"
    assert_selector "button[title='Elmo: Ataque'][aria-pressed=true]"
    assert_equal %w[ ataque ], @mari.pieces.find_by!(kind: "elmo").reload.props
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

  test "Any dungeon hides characters that are done, and combines with the search" do
    filter_by "Any dungeon"
    assert_shown @ereb, @mari
    fill_in "Search character", with: "un"
    assert_shown
    fill_in "Search character", with: ""
    filter_by "Any dungeon"
    assert_shown @ereb, @uno, @mari
  end

  test "a dungeon's chip leaves the characters that still have that dungeon to do" do
    filter_by "Calnat"
    assert_pressed_filters "Calnat"
    assert_shown @mari
    filter_by "Calnat"
    assert_pressed_filters
    assert_shown @ereb, @uno, @mari
  end

  test "every dungeon has a chip that looks at that dungeon only" do
    @ereb.update!(dungeons_done: Catalog.dungeon_keys - %w[ abissal tod ])
    @mari.update!(dungeons_done: Catalog.dungeon_keys - %w[ void_4 tod ])
    visit root_path
    { "TOD" => [ @ereb, @mari ], "Calnat" => [], "Abissal" => [ @ereb ], "Ilusões" => [], "Void 1/2/3" => [],
      "Void 4" => [ @mari ] }.each do |name, shown|
      filter_by name
      assert_shown(*shown)
      filter_by name
      assert_shown @ereb, @uno, @mari
    end
  end

  test "with several chips on, a character with any of those dungeons left stays" do
    @ereb.update!(dungeons_done: Catalog.dungeon_keys - %w[ abissal ])
    @mari.update!(dungeons_done: Catalog.dungeon_keys - %w[ void_4 ])
    visit root_path
    filter_by "Abissal"
    assert_shown @ereb
    filter_by "Void 4"
    assert_pressed_filters "Abissal", "Void 4"
    assert_shown @ereb, @mari
    filter_by "Abissal"
    assert_shown @mari
  end

  test "Any dungeon and the dungeons' own chips take each other's place" do
    filter_by "TOD"
    filter_by "Abissal"
    filter_by "Any dungeon"
    assert_pressed_filters "Any dungeon"
    assert_shown @ereb, @mari
    @mari.update!(dungeons_done: Catalog.dungeon_keys - %w[ void_4 ])
    visit root_path
    filter_by "Any dungeon"
    assert_shown @ereb, @mari
    filter_by "TOD"
    assert_pressed_filters "TOD"
    assert_shown @ereb
  end

  test "a dungeon's chip combines with the search, and no match says so" do
    filter_by "TOD"
    fill_in "Search character", with: "mar"
    assert_shown @mari
    fill_in "Search character", with: "uno"
    assert_shown
    assert_text "No characters match"
  end

  test "ticking a dungeon keeps the search in place" do
    fill_in "Search character", with: "ere"
    within("##{dom_id(@ereb, :card)}") { click_button "TOD" }
    assert_selector "##{dom_id(@ereb, :card)} button[aria-pressed=true]", text: "TOD"
    assert_selector "##{dom_id(@ereb, :card)} [data-period=daily]", text: /0 left/i
    assert_field "Search character", with: "ere"
    assert_selector "[data-board-target=card]", count: 1
    assert @ereb.reload.dungeon_done?("tod")
  end

  test "Abissal is ticked among the week's dungeons" do
    within(card(@ereb)) do
      assert_selector "[data-period=weekly]", text: /4 left/i
      click_button "Abissal"
      assert_selector "[data-period=weekly] button[aria-pressed=true]", text: "Abissal"
      assert_selector "[data-period=weekly]", text: /3 left/i
      assert_selector "[data-period=daily]", text: /1 left/i
    end
    assert_selector "#summary [data-stat=weekly]", text: "7/12"
    assert_equal %w[ abissal calnat ], @ereb.reload.dungeons_done.sort
  end

  test "a tick leaves the cards the search hid hidden" do
    fill_in "Search character", with: "ere"
    within(card(@ereb)) { click_button "TOD" }
    assert_selector "#{card(@ereb)} button[aria-pressed=true]", text: "TOD"
    [ @uno, @mari ].each { |character| assert_selector card(character), visible: :hidden }
    assert_selector "[data-board-target=card]", count: 1
  end

  test "a card hidden before the reply to its tick arrives stays hidden" do
    fill_in "Search character", with: "uno"
    assert_selector card(@ereb), visible: :hidden
    page.execute_script("document.querySelector(arguments[0]).click()", "#{card(@ereb)} form[action*='/tod/'] button")
    assert_selector "#{card(@ereb)}[data-left='abissal ilusoes void_123 void_4']", visible: :all
    assert_selector card(@ereb), visible: :hidden
    assert_selector "[data-board-target=card]", count: 1
  end

  test "ticking the last dungeon leaves the card in place until the filter is used again" do
    @ereb.update!(dungeons_done: Catalog.dungeon_keys - %w[ tod ])
    visit root_path
    filter_by "Any dungeon"
    within(card(@ereb)) { click_button "TOD" }
    assert_selector "#{card(@ereb)} [data-period=daily]", text: /0 left/i
    assert_shown @ereb, @mari
    filter_by "Any dungeon"
    filter_by "Any dungeon"
    assert_shown @mari
  end

  test "ticking the dungeon the board is narrowed to leaves the card in place until the chip is used again" do
    filter_by "TOD"
    assert_shown @ereb, @mari
    within(card(@ereb)) { click_button "TOD" }
    assert_selector "#{card(@ereb)} button[aria-pressed=true]", text: "TOD"
    assert_shown @ereb, @mari
    assert_pressed_filters "TOD"
    filter_by "TOD"
    filter_by "TOD"
    assert_shown @mari
    assert @ereb.reload.dungeon_done?("tod")
  end

  test "a chip pressed before the reply to another tick on its card and released after it is saved" do
    within(card(@ereb)) do
      page.driver.browser.action.move_to(find_button("Void 4").native).click_and_hold.perform
      find_button("TOD").execute_script("this.click()") # The mouse is busy holding the other chip.
      assert_selector "button[aria-pressed=true]", text: "TOD"
      page.driver.browser.action.release.perform
      assert_selector "button[aria-pressed=true]", text: "Void 4"
    end
    assert_equal %w[ calnat tod void_4 ], @ereb.reload.dungeons_done.sort
  end

  test "keyboard focus stays on the chip after a tick" do
    within(card(@ereb)) do
      find_button("TOD").send_keys(:space)
      assert_selector "button[aria-pressed=true]", text: "TOD"
      assert_selector "button:focus", text: "TOD"
      page.driver.browser.switch_to.active_element.send_keys(:space)
      assert_selector "button[aria-pressed=false]", text: "TOD"
    end
    assert_not @ereb.reload.dungeon_done?("tod")
  end

  test "a click in a window that is behind does what that window shows" do
    behind = open_new_window
    within_window(behind) { visit root_path }
    within(card(@ereb)) { click_button "TOD" }
    assert_selector "#{card(@ereb)} button[aria-pressed=true]", text: "TOD"
    within_window(behind) do
      assert_selector "#{card(@ereb)} button[aria-pressed=false]", text: "TOD"
      within(card(@ereb)) { click_button "TOD" }
      assert_selector "#{card(@ereb)} button[aria-pressed=true]", text: "TOD"
    end
    assert @ereb.reload.dungeon_done?("tod")
  ensure
    behind&.close
  end

  test "a tick that gets no answer shows the banner and no tick, and the next saved one hides the banner" do
    without_answers do
      within(card(@ereb)) { click_button "TOD" }
      assert_selector "#save-error", text: "Could not save"
      assert_selector "#{card(@ereb)} button[aria-pressed=false]:not([aria-disabled])", text: "TOD"
    end
    assert_not @ereb.reload.dungeon_done?("tod")

    within(card(@ereb)) { click_button "TOD" }
    assert_selector "#{card(@ereb)} button[aria-pressed=true]", text: "TOD"
    assert_no_selector "#save-error"
    assert @ereb.reload.dungeon_done?("tod")
  end

  test "a failed request shows the save-failure banner" do
    assert_no_selector "#save-error"
    page.execute_script("document.dispatchEvent(new CustomEvent('turbo:fetch-request-error', { bubbles: true }))")
    assert_selector "#save-error", text: "Could not save"
  end

  test "a failed request that could not have been a save shows no banner" do
    # Showing and hiding the banner first proves that its controller is listening.
    dispatch "turbo:fetch-request-error", request: { isSafe: false }
    assert_selector "#save-error", text: "Could not save"
    dispatch "turbo:submit-end", success: true
    assert_no_selector "#save-error"

    dispatch "turbo:fetch-request-error", request: { isSafe: true }
    assert_no_selector "#save-error", wait: 0
  end

  private
    def card(character) = "##{dom_id(character, :card)}"

    # Presses or lets go of a chip of the "Still to do" row. The cards have buttons of the same names.
    def filter_by(name)
      within(".dungeon-filters") { click_button name, exact: true }
    end

    def assert_pressed_filters(*names)
      assert_selector ".dungeon-filters button[aria-pressed=true]", count: names.size
      names.each { |name| assert_selector ".dungeon-filters button[aria-pressed=true]", exact_text: name }
    end

    # Exactly these cards are on the board.
    def assert_shown(*characters)
      assert_selector "[data-board-target=card]", count: characters.size
      characters.each { |character| assert_selector card(character) }
    end

    def dispatch(event, **detail)
      page.execute_script(<<~JS, event, detail)
        document.dispatchEvent(new CustomEvent(arguments[0], { bubbles: true, detail: arguments[1] }))
      JS
    end
end
