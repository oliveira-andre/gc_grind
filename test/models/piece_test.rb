require "test_helper"

class PieceTest < ActiveSupport::TestCase
  setup do
    @character = create_character
    @elmo = @character.pieces.find_by!(kind: "elmo")
    @anel = @character.pieces.find_by!(kind: "anel")
  end

  test "kind must be a catalog piece, once per character" do
    assert_not @character.pieces.build(kind: "cinto").valid?
    assert_not @character.pieces.build(kind: "elmo").valid?
  end

  test "label" do
    assert_equal "Máscara", @character.pieces.find_by!(kind: "mascara").label
  end

  test "toggle_owned! flips" do
    assert_equal true, @elmo.toggle_owned!
    assert @elmo.reload.owned
    assert_equal false, @elmo.toggle_owned!
  end

  test "toggle_prop! flips a prop that applies" do
    assert_equal true, @elmo.toggle_prop!("back_attack")
    assert @elmo.reload.prop?("back_attack")
    assert_equal false, @elmo.toggle_prop!("back_attack")
    assert_not @elmo.reload.prop?("back_attack")
  end

  test "toggle_prop! refuses back attack on anel and props that are not in the lists" do
    assert_raises(ArgumentError) { @anel.toggle_prop!("back_attack") }
    assert_raises(ArgumentError) { @elmo.toggle_prop!("lifesteal") }
    assert_equal [ [], [] ], [ @anel.reload.props, @elmo.reload.props ]
  end

  test "two prop ticks from stale copies both land" do
    first = Piece.find(@elmo.id)
    second = Piece.find(@elmo.id)
    first.toggle_prop!("ataque")
    second.toggle_prop!("dano_critico")
    assert_equal %w[ ataque dano_critico ], @elmo.reload.props.sort
  end

  test "props_count ignores props that do not apply or are not in the lists" do
    @anel.update_columns(props: %w[ ataque back_attack lifesteal ])
    assert_equal 1, @anel.props_count
    assert_equal 4, @anel.props_total
    assert_equal 5, @elmo.props_total
  end

  test "complete? when every prop that applies is ticked" do
    @anel.update!(props: %w[ acerto_critico dano_critico ataque ataque_especial ])
    @elmo.update!(props: %w[ acerto_critico dano_critico ataque ataque_especial ])
    assert @anel.complete?
    assert_not @elmo.complete?
  end
end
