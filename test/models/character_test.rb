require "test_helper"

class CharacterTest < ActiveSupport::TestCase
  test "a new character gets one piece per catalog piece, none owned" do
    character = create_character
    assert_equal Catalog.piece_keys.sort, character.pieces.pluck(:kind).sort
    assert character.pieces.none?(&:owned)
  end

  test "defaults" do
    character = create_character
    assert_equal [ 0, [], "falta", false, nil, false, [] ],
      [ character.power_k, character.dungeons_done, character.tier, character.infinito_3,
        character.frag_infinito, character.cristais_missoes, character.titles ]
  end

  test "name is required and unique" do
    create_character(name: "EREB")
    assert_not Character.new(name: "EREB", position: 2).valid?
    assert_not Character.new(name: "", position: 2).valid?
  end

  test "power is a whole number from 0 to 99999" do
    character = create_character
    [ "-1", "12.5", "abc", "", "100000", "99999999999" ].each do |bad|
      character.power_k = bad
      assert_not character.valid?, bad.inspect
    end
    %w[ 0 750 99999 ].each do |good|
      character.power_k = good
      assert character.valid?, good.inspect
    end
  end

  test "frag infinito is empty or a whole number from 0" do
    character = create_character
    [ nil, "", "0", "7" ].each { |good| character.frag_infinito = good; assert character.valid?, good.inspect }
    [ "-1", "1.5", "abc" ].each { |bad| character.frag_infinito = bad; assert_not character.valid?, bad.inspect }
  end

  test "tier must be in the lists" do
    character = create_character
    character.tier = "mitico"
    assert_not character.valid?
  end

  test "toggle_dungeon! flips a dungeon and says whether it is now done" do
    character = create_character
    assert_equal true, character.toggle_dungeon!("tod")
    assert character.reload.dungeon_done?("tod")
    assert_equal false, character.toggle_dungeon!("tod")
    assert_not character.reload.dungeon_done?("tod")
  end

  test "toggle_dungeon! refuses a dungeon that is not in the lists" do
    character = create_character
    assert_raises(ArgumentError) { character.toggle_dungeon!("void_9") }
    assert_equal [], character.reload.dungeons_done
  end

  test "two dungeon ticks from stale copies both land" do
    character = create_character
    first = Character.find(character.id)
    second = Character.find(character.id)
    first.toggle_dungeon!("tod")
    second.toggle_dungeon!("calnat")
    assert_equal %w[ calnat tod ], character.reload.dungeons_done.sort
  end

  test "toggle_title! flips, refuses unknown titles, and survives stale copies" do
    character = create_character
    assert_equal true, character.toggle_title!("renak")
    assert character.reload.title?("renak")
    assert_raises(ArgumentError) { character.toggle_title!("campeao") }
    stale = Character.find(character.id)
    character.toggle_title!("vazio_1")
    stale.toggle_title!("harkyon")
    assert_equal %w[ harkyon renak vazio_1 ], character.reload.titles.sort
  end

  test "power_label" do
    assert_equal "1200K", create_character(power_k: 1200).power_label
  end

  test "previous_character and next_character follow position" do
    ereb = create_character(name: "EREB", position: 1)
    uno = create_character(name: "UNO", position: 2)
    iris = create_character(name: "IRIS", position: 3)
    assert_nil ereb.previous_character
    assert_equal uno, ereb.next_character
    assert_equal ereb, uno.previous_character
    assert_equal iris, uno.next_character
    assert_nil iris.next_character
  end

  test "a bad number gets one plain message, whatever is wrong with it" do
    character = create_character(name: "MESSAGES", position: 99)

    [ "", "abc", "12.5", "-5", "100000", "99999999999" ].each do |bad|
      character.power_k = bad
      assert_not character.valid?, bad.inspect
      assert_equal [ "Power must be a whole number from 0 to 99999" ], character.errors.full_messages, bad.inspect
    end
    character.restore_attributes

    [ "abc", "12.5", "-1", "1000000", "99999999999" ].each do |bad|
      character.frag_infinito = bad
      assert_not character.valid?, bad.inspect
      assert_equal [ "Frag Infinito must be empty or a whole number from 0 to 999999" ],
        character.errors.full_messages, bad.inspect
    end
  end
end
