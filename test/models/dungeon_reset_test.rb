require "test_helper"

class DungeonResetTest < ActiveSupport::TestCase
  setup do
    @ereb = create_character(name: "EREB", position: 1, power_k: 750, tier: "caos", infinito_3: true,
                             infinite_cycle: true, frag_infinito: 12, cristais_missoes: true, titles: %w[ vazio_1 ],
                             dungeons_done: Catalog.dungeon_keys)
    @uno = create_character(name: "UNO", position: 2, power_k: 1200, dungeons_done: %w[ tod void_4 ])
    own(@ereb, %w[ elmo anel ])
    set_props(@ereb, "elmo", %w[ ataque back_attack ])
  end

  def kept_state
    [ Character.order(:id).map { |character| character.attributes.except("dungeons_done") },
      Piece.order(:id).map(&:attributes) ]
  end

  test "daily clears TOD and Calnat for everyone and nothing else" do
    before = kept_state
    assert_equal 2, DungeonReset.run!("daily", profile.characters)
    assert_equal %w[ abissal ilusoes void_123 void_4 ], @ereb.reload.dungeons_done.sort
    assert_equal %w[ void_4 ], @uno.reload.dungeons_done
    assert_equal before, kept_state
  end

  test "weekly clears Abissal, Ilusões and the Voids for everyone and nothing else" do
    before = kept_state
    assert_equal 2, DungeonReset.run!("weekly", profile.characters)
    assert_equal %w[ calnat tod ], @ereb.reload.dungeons_done.sort
    assert_equal %w[ tod ], @uno.reload.dungeons_done
    assert_equal before, kept_state
  end

  test "all clears every dungeon and nothing else" do
    before = kept_state
    assert_equal 2, DungeonReset.run!(:all, profile.characters)
    assert_equal [ [], [] ], [ @ereb.reload.dungeons_done, @uno.reload.dungeons_done ]
    assert_equal before, kept_state
  end

  test "an unknown scope raises and changes nothing" do
    [ "monthly", "", nil ].each do |scope|
      assert_raises(ArgumentError) { DungeonReset.run!(scope, profile.characters) }
    end
    assert_equal Catalog.dungeon_keys.sort, @ereb.reload.dungeons_done.sort
  end

  test "daily leaves a stored key it does not know alone" do
    @uno.update_columns(dungeons_done: %w[ tod old_raid ])
    DungeonReset.run!("daily", profile.characters)
    assert_equal %w[ old_raid ], @uno.reload.dungeons_done
  end

  test "a reset whose period has no dungeons changes nothing" do
    stub_const(Catalog, :DUNGEONS, Catalog.dungeons(:weekly)) do
      assert_equal 2, DungeonReset.run!("daily", profile.characters)
    end
    assert_equal [ Catalog.dungeon_keys, %w[ tod void_4 ] ], [ @ereb.reload.dungeons_done, @uno.reload.dungeons_done ]
  end

  test "a reset clears the dungeons of the characters it is given and of no other profile" do
    other = Profile.create!(username: "other")
    theirs = create_character(name: "EREB", position: 1, profile: other, dungeons_done: Catalog.dungeon_keys)

    DungeonReset::SCOPES.each do |scope|
      assert_equal 2, DungeonReset.run!(scope, profile.characters), scope
      assert_equal Catalog.dungeon_keys, theirs.reload.dungeons_done, scope
    end
    assert_equal [ [], [] ], [ @ereb.reload.dungeons_done, @uno.reload.dungeons_done ]
  end
end
