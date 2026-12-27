require "application_system_test_case"

# "Tick for several": characters chosen by name in one place, then a dungeon ticked for all of them.
class BatchSystemTest < ApplicationSystemTestCase
  setup do
    @ereb = create_character(name: "EREB", position: 1, dungeons_done: %w[ calnat ])
    @uno = create_character(name: "UNO", position: 2)
    @mari = create_character(name: "MARI", position: 3)
    visit root_path
  end

  test "the strip is closed until it is asked for" do
    assert_no_selector ".batch-who button"
    open_the_strip
    assert_selector ".batch-who button", count: 3
    assert_selector ".batch", text: /none chosen/i
  end

  test "a dungeon is ticked for everyone chosen and for nobody else" do
    open_the_strip
    choose_characters "EREB", "MARI"
    assert_selector ".batch", text: /2 chosen/i
    tick_for_all "TOD"
    assert_box "TOD", "true"
    [ @ereb, @mari ].each { |character| assert_selector "#{card(character)} button[aria-pressed=true]", text: "TOD" }
    assert_selector "#{card(@uno)} button[aria-pressed=false]", text: "TOD"
    assert_selector "#{card(@ereb)} [data-period=daily]", text: /0 left/i
    assert_selector "#summary [data-stat=daily]", text: "3/6"
    assert_equal [ %w[ calnat tod ], [], %w[ tod ] ], done
  end

  test "several dungeons one after the other for the same characters" do
    open_the_strip
    choose_characters "UNO", "MARI"
    [ "TOD", "Abissal", "Void 4" ].each do |name|
      tick_for_all name
      assert_box name, "true"
    end
    assert_selector ".batch-who button[aria-pressed=true]", count: 2
    assert_equal [ %w[ calnat ], %w[ abissal tod void_4 ], %w[ abissal tod void_4 ] ], done
  end

  test "a box shows a dash while only some of the chosen have done it; pressing ticks it for all, again unticks it for all" do
    open_the_strip
    choose_characters "EREB", "MARI"
    assert_box "Calnat", "mixed"
    assert_box "TOD", "false"
    tick_for_all "Calnat"
    assert_box "Calnat", "true"
    assert_equal [ %w[ calnat ], [], %w[ calnat ] ], done
    tick_for_all "Calnat"
    assert_box "Calnat", "false"
    assert_equal [ [], [], [] ], done
  end

  test "the boxes follow who is chosen" do
    open_the_strip
    choose_characters "EREB"
    assert_box "Calnat", "true"
    choose_characters "MARI"
    assert_box "Calnat", "mixed"
    choose_characters "EREB"
    assert_box "Calnat", "false"
    assert_selector ".batch", text: /1 chosen/i
  end

  test "Select all chooses every character, and a dungeon is then ticked for all of them" do
    open_the_strip
    within(".batch") { click_button "Select all" }
    assert_selector ".batch-who button[aria-pressed=true]", count: 3
    assert_selector ".batch", text: /3 chosen/i
    assert_box "Calnat", "mixed"
    tick_for_all "TOD"
    assert_box "TOD", "true"
    assert_selector "#summary [data-stat=daily]", text: "2/6"
    assert_equal [ %w[ calnat tod ], %w[ tod ], %w[ tod ] ], done
  end

  test "Select all is there while somebody is not chosen, and adds to who was chosen already" do
    open_the_strip
    choose_characters "UNO"
    within(".batch") do
      assert_button "Select all"
      click_button "Select all"
      assert_no_button "Select all"
      assert_button "Clear"
    end
    assert_selector ".batch-who button[aria-pressed=true]", count: 3

    choose_characters "MARI"
    assert_selector ".batch", text: /2 chosen/i
    within(".batch") { assert_button "Select all" }

    within(".batch") { click_button "Clear" }
    assert_selector ".batch-who button[aria-pressed=true]", count: 0
    within(".batch") { assert_button "Select all" }
  end

  test "Select all chooses the characters the search hides too" do
    open_the_strip
    fill_in "Search character", with: "uno"
    within(".batch") { click_button "Select all" }
    assert_selector ".batch", text: /3 chosen/i
    tick_for_all "Void 4"
    assert_box "Void 4", "true"
    assert_equal [ %w[ calnat void_4 ], %w[ void_4 ], %w[ void_4 ] ], done
  end

  test "a character let go of is not ticked with the others any more" do
    open_the_strip
    choose_characters "EREB", "UNO", "MARI"
    choose_characters "UNO"
    tick_for_all "TOD"
    assert_box "TOD", "true"
    assert_equal [ %w[ calnat tod ], [], %w[ tod ] ], done
  end

  test "the dungeons cannot be pressed until somebody is chosen, and Clear lets go of everyone" do
    open_the_strip
    assert_selector ".batch-dungeons button[disabled]", count: Catalog.dungeons.size
    assert_no_button "Clear"
    choose_characters "UNO", "EREB"
    assert_selector ".batch-dungeons button:not([disabled])", count: Catalog.dungeons.size
    within(".batch") { click_button "Clear" }
    assert_selector ".batch-who button[aria-pressed=true]", count: 0
    assert_selector ".batch-dungeons button[disabled]", count: Catalog.dungeons.size
    assert_selector ".batch", text: /none chosen/i
    assert_no_button "Clear"
  end

  test "a tick on a card shows in the boxes, and the choice survives it" do
    open_the_strip
    choose_characters "MARI"
    assert_box "Abissal", "false"
    within(card(@mari)) { click_button "Abissal" }
    assert_box "Abissal", "true"
    assert_selector ".batch-who button[aria-pressed=true]", exact_text: "MARI"
  end

  test "who is chosen is ticked even while the search hides its card, and the card stays hidden" do
    open_the_strip
    choose_characters "EREB", "MARI"
    fill_in "Search character", with: "uno"
    assert_selector card(@ereb), visible: :hidden
    tick_for_all "Void 4"
    assert_box "Void 4", "true"
    assert_selector card(@ereb), visible: :hidden
    assert_selector "[data-board-target=card]", count: 1
    assert_equal [ %w[ calnat void_4 ], [], %w[ void_4 ] ], done
  end

  test "a tick for several that gets no answer shows the banner and ticks nothing" do
    open_the_strip
    choose_characters "EREB", "MARI"
    without_answers do
      tick_for_all "TOD"
      assert_selector "#save-error", text: "Could not save"
    end
    assert_box "TOD", "false"
    assert_equal [ %w[ calnat ], [], [] ], done
    tick_for_all "TOD"
    assert_box "TOD", "true"
    assert_no_selector "#save-error"
  end

  private
    def open_the_strip = find("details.batch summary").click

    def choose_characters(*names)
      within(".batch-who") { names.each { |name| click_button name, exact: true } }
    end

    def tick_for_all(name)
      within(".batch-dungeons") { click_button name, exact: true }
    end

    # true: everyone chosen has done it. mixed: some have. false: nobody has.
    def assert_box(name, state)
      assert_selector ".batch-dungeons button[aria-pressed=#{state}]", exact_text: name
    end

    def card(character) = "##{dom_id(character, :card)}"

    def done = [ @ereb, @uno, @mari ].map { |character| character.reload.dungeons_done.sort }
end
