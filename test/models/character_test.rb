require "test_helper"

class CharacterTest < ActiveSupport::TestCase
  test "a new character gets one piece per catalog piece, none owned" do
    character = create_character
    assert_equal Catalog.piece_keys.sort, character.pieces.pluck(:kind).sort
    assert character.pieces.none?(&:owned)
  end

  test "defaults" do
    character = create_character
    assert_equal [ 0, [], "falta", false, false, nil, false, [] ],
      [ character.power_k, character.dungeons_done, character.tier, character.infinito_3, character.infinite_cycle,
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

  test "a stored tier that left the lists does not stand in the way of other saves" do
    character = create_character
    character.update_columns(tier: "mitico")
    character = Character.find(character.id)
    character.toggle_dungeon!("tod")
    character.update!(power_k: 800)
    assert_equal [ %w[ tod ], 800, "mitico" ],
      [ character.reload.dungeons_done, character.power_k, character.tier ]
  end

  test "a new character goes to the end of the board" do
    create_character(name: "EREB", position: 1)
    create_character(name: "UNO", position: 2)
    profile.characters.create!(name: "IRIS")
    assert_equal %w[ EREB UNO IRIS ], Character.ordered.pluck(:name)
  end

  test "a character that leaves the board leaves no gap behind" do
    create_character(name: "EREB", position: 1)
    uno = create_character(name: "UNO", position: 2)
    create_character(name: "IRIS", position: 3)
    uno.destroy!
    assert_equal [ [ "EREB", 1 ], [ "IRIS", 2 ] ], Character.ordered.pluck(:name, :position)
  end

  test "a position already shared does not stand in the way of other saves" do
    create_character(name: "EREB", position: 1)
    uno = create_character(name: "UNO", position: 2)
    uno.update_columns(position: 1)
    Character.find(uno.id).toggle_dungeon!("tod")
    assert uno.reload.dungeon_done?("tod")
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

  test "toggle_dungeon! and toggle_title! set the wanted state instead of flipping when given one" do
    character = create_character
    2.times { assert_equal true, character.toggle_dungeon!("tod", on: true) }
    2.times { assert_equal true, character.toggle_title!("renak", on: true) }
    assert_equal [ %w[ tod ], %w[ renak ] ], [ character.reload.dungeons_done, character.titles ]
    2.times { assert_equal false, character.toggle_dungeon!("tod", on: false) }
    2.times { assert_equal false, character.toggle_title!("renak", on: false) }
    assert_equal [ [], [] ], [ character.reload.dungeons_done, character.titles ]
  end

  test "a wanted state is set whatever a stale copy believed, and other ticks survive" do
    character = create_character(dungeons_done: %w[ calnat ])
    stale = Character.find(character.id)
    character.toggle_dungeon!("tod", on: true)
    character.toggle_dungeon!("calnat", on: false)
    stale.toggle_dungeon!("tod", on: true)
    stale.toggle_dungeon!("calnat", on: false)
    assert_equal %w[ tod ], character.reload.dungeons_done
  end

  test "a wanted state for an unknown dungeon or title is refused" do
    character = create_character
    [ true, false ].each do |on|
      assert_raises(ArgumentError) { character.toggle_dungeon!("void_9", on:) }
      assert_raises(ArgumentError) { character.toggle_title!("campeao", on:) }
    end
    assert_equal [ [], [] ], [ character.reload.dungeons_done, character.titles ]
  end

  test "power_label" do
    assert_equal "1200K", create_character(power_k: 1200).power_label
  end

  test "a name is taken once in a profile, and free in every other" do
    create_character(name: "EREB", position: 1)
    again = profile.characters.new(name: "EREB")
    assert_not again.valid?
    assert_equal [ "Name has already been taken" ], again.errors.full_messages
    assert Profile.create!(username: "other").characters.new(name: "EREB").valid?
  end

  test "each profile has its own order: a move or a newcomer in one leaves the other as it was" do
    other = Profile.create!(username: "other")
    mine = %w[ EREB UNO IRIS ].map.with_index(1) { |name, position| create_character(name:, position:) }
    theirs = %w[ EREB UNO IRIS ].map.with_index(1) { |name, position| create_character(name:, position:, profile: other) }

    mine.last.insert_at(1)
    profile.characters.create!(name: "KALLIA")
    mine.first.destroy!

    assert_equal [ [ "IRIS", 1 ], [ "UNO", 2 ], [ "KALLIA", 3 ] ], profile.characters.ordered.pluck(:name, :position)
    assert_equal [ [ "EREB", 1 ], [ "UNO", 2 ], [ "IRIS", 3 ] ], other.characters.ordered.pluck(:name, :position)
    assert_equal theirs.map(&:updated_at), theirs.map { |character| character.reload.updated_at }
  end

  test "previous_character and next_character stay inside the profile" do
    other = Profile.create!(username: "other")
    create_character(name: "EREB", position: 1, profile: other)
    uno = create_character(name: "UNO", position: 2)
    create_character(name: "IRIS", position: 3, profile: other)
    assert_equal [ nil, nil ], [ uno.previous_character, uno.next_character ]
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
