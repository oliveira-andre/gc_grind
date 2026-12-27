require "test_helper"

class CharacterCountsTest < ActiveSupport::TestCase
  setup do
    @character = create_character(dungeons_done: %w[ calnat ilusoes ])
    own(@character, %w[ elmo arma anel ])
    set_props(@character, "elmo", %w[ acerto_critico dano_critico ataque ataque_especial back_attack ])
    set_props(@character, "anel", %w[ acerto_critico dano_critico ])
  end

  test "dungeons left by period" do
    assert_equal [ 1, 3, 4 ],
      [ @character.dungeons_left(:daily), @character.dungeons_left(:weekly), @character.dungeons_left ]
  end

  test "which dungeons are left, in the lists' order" do
    assert_equal %w[ tod abissal void_123 void_4 ], @character.dungeons_left_keys
    assert_equal [ %w[ tod ], %w[ abissal void_123 void_4 ] ],
      [ @character.dungeons_left_keys(:daily), @character.dungeons_left_keys(:weekly) ]
    @character.update!(dungeons_done: Catalog.dungeon_keys)
    assert_equal [], @character.dungeons_left_keys
  end

  test "a stored dungeon that is no longer in the lists changes nothing" do
    @character.update_columns(dungeons_done: %w[ calnat old_raid ])
    assert_equal [ 1, 4 ], [ @character.dungeons_left(:daily), @character.dungeons_left(:weekly) ]
  end

  test "gear" do
    assert_equal [ 3, 17 ], [ @character.gear_count, @character.gear_total ]
    assert_equal %w[ Cota Calça Luva Bota Capa Diadema Máscara Asas Facas Escudo Brinco Piercing Colar Tornozeleira ],
      @character.missing_pieces.map(&:label)
  end

  test "colar and tornozeleira count as gear and never as props or pieces at 100%" do
    own(@character, %w[ colar tornozeleira ])
    assert_equal [ 5, 17 ], [ @character.gear_count, @character.gear_total ]
    assert_equal [ 7, 72, 1 ],
      [ @character.props_count, @character.props_total, @character.complete_pieces_count ]
  end

  test "props" do
    assert_equal [ 7, 72, 1 ],
      [ @character.props_count, @character.props_total, @character.complete_pieces_count ]
  end

  test "mp in the place of another prop changes no total: 72 props a character, a full piece at 100%" do
    set_props(@character, "elmo", %w[ acerto_critico dano_critico ataque ataque_especial mp ])
    set_props(@character, "anel", %w[ acerto_critico dano_critico ataque mp ])
    assert_equal [ 9, 72, 2 ],
      [ @character.props_count, @character.props_total, @character.complete_pieces_count ]
  end

  test "a character with every piece full has all 72 props, with or without mp" do
    Catalog.pieces_with_props.each do |piece|
      set_props(@character, piece.key, Catalog.prop_keys_for(piece.key).last(piece.slots))
    end
    assert_equal [ 72, 72, 15 ],
      [ @character.props_count, @character.props_total, @character.complete_pieces_count ]
  end

  test "a piece whose kind left the lists is skipped everywhere" do
    Piece.where(character: @character, kind: "elmo").update_all(kind: "cinto")
    @character.reload
    assert_equal Catalog.piece_keys - [ "elmo" ], @character.ordered_pieces.map(&:kind)
    assert_equal [ 2, 2, 0 ], [ @character.gear_count, @character.props_count, @character.complete_pieces_count ]
  end
end
