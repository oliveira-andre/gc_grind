require "test_helper"

class BoardTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier

  setup do
    @ereb = create_character(name: "EREB", position: 2, power_k: 750,
                             dungeons_done: %w[ calnat ilusoes void_123 void_4 ])
    @uno = create_character(name: "UNO", position: 1, power_k: 1200)
    own(@ereb, Catalog.piece_keys - %w[ mascara asas tornozeleira ])
  end

  test "lists every character in position order" do
    get root_path
    assert_response :success
    assert_equal %w[ UNO EREB ], css_select("[data-board-target=card] h2").map { |heading| heading.text.strip }
  end

  test "a card shows power, dungeons left, missing gear and props" do
    get root_path
    assert_select "##{dom_id(@uno, :card)}[data-left=?]", Catalog.dungeon_keys.join(" ")
    assert_select "##{dom_id(@ereb, :card)}[data-name=ereb][data-left='tod abissal']" do
      assert_select "*", text: /750K/
      assert_select "[data-period=daily]", text: /Today · 1 left/
      assert_select "[data-period=weekly]", text: /This week · 1 left/
      assert_select "[data-period=daily] button[aria-pressed=true]", text: "Calnat"
      assert_select "[data-period=daily] button[aria-pressed=false]", text: "TOD"
      assert_equal [ "Abissal", "Ilusões", "Void 1/2/3", "Void 4" ], css_select("##{dom_id(@ereb, :card)} [data-period=weekly] button").map { |button| button.text.strip }
      assert_select "[data-period=weekly] button[aria-pressed=false]", text: "Abissal"
      assert_select "[data-period=weekly] button[aria-pressed=true]", 3
      assert_select "*", text: /Gear\s+14\/17/
      assert_select "*", text: /missing: Máscara, Asas, Tornozeleira/
      assert_select "*", text: /Props\s+0\/72/
    end
  end

  test "a card with nothing left says so with an empty list" do
    @ereb.update!(dungeons_done: Catalog.dungeon_keys)
    get root_path
    assert_select "##{dom_id(@ereb, :card)}[data-left='']"
  end

  test "the board has a filter chip for any dungeon and one for each dungeon, none of them on" do
    get root_path
    assert_select ".dungeon-filters[role=group][aria-labelledby=dungeon-filters-label]" do
      assert_select "#dungeon-filters-label", text: "Still to do"
      assert_equal [ "Any dungeon", "TOD", "Calnat", "Abissal", "Ilusões", "Void 1/2/3", "Void 4" ],
        css_select(".dungeon-filters button").map { |button| button.text.strip }
      assert_equal [ nil ] + Catalog.dungeon_keys,
        css_select(".dungeon-filters button").map { |button| button["data-dungeon"] }
      assert_select "button[type=button][aria-pressed=false]", 7
    end
    assert_select "input[type=checkbox]", 0
  end

  test "the summary adds everyone up" do
    get root_path
    assert_select "#summary [data-stat=daily]", text: /Daily left\s+3\/4/
    assert_select "#summary [data-stat=weekly]", text: /Weekly left\s+5\/8/
    assert_select "#summary [data-stat=props]", text: /Props\s+0\/144/
    assert_select "#summary [data-stat=pieces]", text: /Pieces at 100%\s+0\/30/
  end

  test "ticking a dungeon saves it and re-renders the card and the summary" do
    post toggle_dungeon_character_path(@ereb, key: "tod"), as: :turbo_stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert @ereb.reload.dungeon_done?("tod")
    assert_select "turbo-stream[action=replace][target=?]", dom_id(@ereb, :card)
    assert_select "turbo-stream[action=replace][target=summary]"
  end

  test "ticking again unticks" do
    2.times { post toggle_dungeon_character_path(@ereb, key: "tod"), as: :turbo_stream }
    assert_not @ereb.reload.dungeon_done?("tod")
  end

  test "a tick that says what it wants is set, not flipped" do
    2.times { post toggle_dungeon_character_path(@ereb, key: "tod"), params: { on: "true" }, as: :turbo_stream }
    assert_response :success
    assert @ereb.reload.dungeon_done?("tod")
    2.times { post toggle_dungeon_character_path(@ereb, key: "tod"), params: { on: "false" }, as: :turbo_stream }
    assert_not @ereb.reload.dungeon_done?("tod")
  end

  test "each dungeon button asks for the opposite of what it shows" do
    get root_path
    assert_select "##{dom_id(@ereb, :card)}" do
      assert_select "form[action$='/tod/toggle'] input[name=on][value=true]"
      assert_select "form[action$='/calnat/toggle'] input[name=on][value=false]"
    end
  end

  test "the card is morphed, so a click under way on it is not lost" do
    post toggle_dungeon_character_path(@ereb, key: "tod"), as: :turbo_stream
    assert_select "turbo-stream[method=morph][target=?]", dom_id(@ereb, :card)
  end

  test "a dungeon that is not in the lists is refused and stores nothing" do
    post toggle_dungeon_character_path(@ereb, key: "void_9"), as: :turbo_stream
    assert_response :not_found
    assert_equal %w[ calnat ilusoes void_123 void_4 ], @ereb.reload.dungeons_done.sort
  end

  test "without Turbo the tick still saves and returns to the board" do
    post toggle_dungeon_character_path(@ereb, key: "tod")
    assert_redirected_to root_path
    assert @ereb.reload.dungeon_done?("tod")
  end
end
