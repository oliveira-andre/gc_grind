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

  test "a piece whose kind left the lists is skipped everywhere" do
    Piece.where(character: @character, kind: "elmo").update_all(kind: "cinto")
    @character.reload
    assert_equal Catalog.piece_keys - [ "elmo" ], @character.ordered_pieces.map(&:kind)
    assert_equal [ 2, 2, 0 ], [ @character.gear_count, @character.props_count, @character.complete_pieces_count ]
  end
end
