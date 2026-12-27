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

  test "toggle_owned! and toggle_prop! set the wanted state instead of flipping when given one" do
    2.times { assert_equal true, @elmo.toggle_owned!(on: true) }
    2.times { assert_equal true, @elmo.toggle_prop!("ataque", on: true) }
    assert_equal [ true, %w[ ataque ] ], [ @elmo.reload.owned, @elmo.props ]
    2.times { assert_equal false, @elmo.toggle_owned!(on: false) }
    2.times { assert_equal false, @elmo.toggle_prop!("ataque", on: false) }
    assert_equal [ false, [] ], [ @elmo.reload.owned, @elmo.props ]
  end

  test "a wanted state is set whatever a stale copy believed, and other ticks survive" do
    stale = Piece.find(@elmo.id)
    @elmo.toggle_owned!(on: true)
    @elmo.toggle_prop!("ataque", on: true)
    stale.toggle_owned!(on: true)
    stale.toggle_prop!("ataque", on: true)
    stale.toggle_prop!("dano_critico", on: true)
    assert_equal [ true, %w[ ataque dano_critico ] ], [ @elmo.reload.owned, @elmo.props.sort ]
  end

  test "a wanted state for a prop the piece cannot have is refused" do
    [ true, false ].each { |on| assert_raises(ArgumentError) { @anel.toggle_prop!("back_attack", on:) } }
    assert_equal [], @anel.reload.props
  end

  test "props_count ignores props that do not apply or are not in the lists" do
    @anel.update_columns(props: %w[ ataque back_attack lifesteal ])
    assert_equal 1, @anel.props_count
    assert_equal 4, @anel.props_total
    assert_equal 5, @elmo.props_total
  end

  test "a piece without props is owned or not, takes no prop and is never complete" do
    colar = @character.pieces.find_by!(kind: "colar")
    assert_equal [ false, 0, 0 ], [ colar.props?, colar.props_count, colar.props_total ]
    assert_not colar.complete?
    assert_raises(ArgumentError) { colar.toggle_prop!("ataque") }
    assert_equal true, colar.toggle_owned!
    assert_equal [ true, [], false ], [ colar.reload.owned, colar.props, colar.complete? ]
    assert @elmo.props?
  end

  BEST_FIVE = %w[ acerto_critico dano_critico ataque ataque_especial back_attack ].freeze

  test "complete? when it holds as many props as it can: 5 of the 6, and 4 of the 5 on anel" do
    @anel.update!(props: %w[ acerto_critico dano_critico ataque ataque_especial ])
    @elmo.update!(props: %w[ acerto_critico dano_critico ataque ataque_especial ])
    assert @anel.complete?
    assert_not @elmo.complete?
    @elmo.update!(props: BEST_FIVE)
    assert_equal [ true, 5, 5 ], [ @elmo.complete?, @elmo.props_count, @elmo.props_total ]
  end

  test "mp counts like any other prop: with it in the place of another the piece is still at 100%" do
    @elmo.update!(props: BEST_FIVE - %w[ back_attack ] + %w[ mp ])
    @anel.update!(props: %w[ acerto_critico dano_critico ataque mp ])
    assert_equal [ true, 5, 5 ], [ @elmo.complete?, @elmo.props_count, @elmo.props_total ]
    assert_equal [ true, 4, 4 ], [ @anel.complete?, @anel.props_count, @anel.props_total ]
  end

  test "a piece that holds all it can refuses one more prop and says why" do
    @elmo.update!(props: BEST_FIVE)
    error = assert_raises(ActiveRecord::RecordInvalid) { @elmo.toggle_prop!("mp", on: true) }
    assert_includes error.message, "Elmo already holds 5 props, untick one first"
    assert_raises(ActiveRecord::RecordInvalid) { Piece.find(@elmo.id).toggle_prop!("mp") }
    assert_equal BEST_FIVE, @elmo.reload.props

    @anel.update!(props: %w[ acerto_critico dano_critico ataque ataque_especial ])
    error = assert_raises(ActiveRecord::RecordInvalid) { @anel.toggle_prop!("mp", on: true) }
    assert_includes error.message, "Anel already holds 4 props, untick one first"
    assert_equal 4, @anel.reload.props.size
  end

  test "a full piece can swap a prop for another: untick one, tick the other" do
    @elmo.update!(props: BEST_FIVE)
    assert_equal false, @elmo.toggle_prop!("back_attack", on: false)
    assert_equal true, @elmo.toggle_prop!("mp", on: true)
    assert_equal (BEST_FIVE - %w[ back_attack ] + %w[ mp ]).sort, @elmo.reload.props.sort
    assert @elmo.complete?
  end

  test "on a full piece, asking again for a prop it has is not refused, and Have still ticks" do
    @elmo.update!(props: BEST_FIVE)
    assert_equal true, @elmo.toggle_prop!("ataque", on: true)
    assert_equal true, @elmo.toggle_owned!(on: true)
    assert_equal [ true, BEST_FIVE ], [ @elmo.reload.owned, @elmo.props ]
  end

  test "two ticks from stale copies cannot take a piece past what it holds" do
    @elmo.update!(props: BEST_FIVE - %w[ back_attack ])
    first = Piece.find(@elmo.id)
    second = Piece.find(@elmo.id)
    first.toggle_prop!("back_attack", on: true)
    assert_raises(ActiveRecord::RecordInvalid) { second.toggle_prop!("mp", on: true) }
    assert_equal BEST_FIVE.sort, @elmo.reload.props.sort
  end

  test "a piece stored with more props than it holds counts as full, not more, and can still be changed" do
    @elmo.update_columns(props: BEST_FIVE + %w[ mp ])
    assert_equal [ 5, 5, true ], [ @elmo.props_count, @elmo.props_total, @elmo.complete? ]
    assert_equal true, @elmo.toggle_owned!(on: true)
    assert_equal false, @elmo.toggle_prop!("mp", on: false)
    assert_equal BEST_FIVE, @elmo.reload.props
  end
end
