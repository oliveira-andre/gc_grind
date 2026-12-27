require "test_helper"

class CatalogTest < ActiveSupport::TestCase
  test "dungeons are split into daily and weekly, in sheet order" do
    assert_equal %w[ tod calnat ], Catalog.dungeon_keys(:daily)
    assert_equal %w[ abissal ilusoes void_123 void_4 ], Catalog.dungeon_keys(:weekly)
    assert_equal %w[ tod calnat abissal ilusoes void_123 void_4 ], Catalog.dungeon_keys
    assert_equal [ "TOD", "Calnat", "Abissal", "Ilusões", "Void 1/2/3", "Void 4" ], Catalog.dungeons.map(&:label)
    assert_equal [ :weekly, :weekly ], [ Catalog.dungeon("void_4").period, Catalog.dungeon("abissal").period ]
  end

  test "seventeen pieces: the fifteen of the props tab in its order, then colar and tornozeleira" do
    assert_equal %w[ elmo cota calca luva bota capa arma diadema mascara asas facas escudo anel brinco piercing
                     colar tornozeleira ],
      Catalog.piece_keys
    assert_equal "Máscara", Catalog.piece("mascara").label
    assert_equal "Calça", Catalog.piece("calca").label
    assert_equal %w[ Colar Tornozeleira ], %w[ colar tornozeleira ].map { |key| Catalog.piece(key).label }
  end

  test "colar and tornozeleira have no props, so the props of a character stay 72 on 15 pieces" do
    %w[ colar tornozeleira ].each { |key| assert_equal [], Catalog.prop_keys_for(key) }
    assert_equal Catalog.piece_keys - %w[ colar tornozeleira ], Catalog.pieces_with_props.map(&:key)
    assert_equal 72, Catalog.props_per_character
  end

  test "mp is a prop of every piece that has props; back attack does not exist on anel, brinco and piercing" do
    assert_equal %w[ acerto_critico dano_critico ataque ataque_especial back_attack mp ], Catalog.prop_keys_for("elmo")
    %w[ anel brinco piercing ].each do |key|
      assert_equal %w[ acerto_critico dano_critico ataque ataque_especial mp ], Catalog.prop_keys_for(key)
    end
    assert_equal "MP", Catalog::PROPS.last.label
  end

  test "a piece holds one prop fewer than it can choose from, so mp adds a choice and not a prop to have" do
    assert_equal [ 5, 4, 0, 0 ], %w[ elmo anel colar cinto ].map { |key| Catalog.slots_for(key) }
    Catalog.pieces_with_props.each do |piece|
      assert_equal Catalog.prop_keys_for(piece.key).size - 1, piece.slots, piece.key
    end
    assert_equal 72, Catalog.props_per_character
  end

  test "titles and tiers" do
    assert_equal %w[ renak incubadora harkyon vazio_1 ], Catalog.title_keys
    assert_equal %w[ falta em_progresso epicos dimensional caos ], Catalog.tier_keys
    assert_equal [ "Falta", "Em progresso", "Épicos", "Dimensional", "Caos" ], Catalog::TIERS.map(&:label)
  end

  test "unknown keys are nil or empty, never an error" do
    assert_nil Catalog.dungeon("void_9")
    assert_nil Catalog.piece("cinto")
    assert_equal [], Catalog.prop_keys_for("cinto")
  end

  test "the characters of the game, in the order of the wiki's list with the newest last" do
    assert_equal 25, Catalog.character_names.size
    assert_equal %w[ ELESIS LIRE ARME ], Catalog.character_names.first(3)
    assert_equal %w[ KALLIA IRIS EREB ], Catalog.character_names.last(3)
    assert_equal Catalog.character_names, Catalog.character_names.uniq
  end
end
