require "test_helper"

class CharacterOrderTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier

  setup do
    @elesis, @lire, @arme, @lass = %w[ ELESIS LIRE ARME LASS ].map.with_index(1) do |name, position|
      create_character(name:, position:)
    end
  end

  def order = Character.ordered.pluck(:name)

  def move(character, place)
    patch position_character_path(character), params: { position: place }, as: :turbo_stream
  end

  test "moving a character later puts it at that place and the ones between move up" do
    move @elesis, 3
    assert_response :no_content
    assert_equal %w[ LIRE ARME ELESIS LASS ], order
  end

  test "moving a character earlier puts it at that place and the ones between move down" do
    move @lass, 2
    assert_response :no_content
    assert_equal %w[ ELESIS LASS LIRE ARME ], order
  end

  test "moving to the first and to the last place" do
    move @arme, 1
    move @elesis, 4
    assert_equal %w[ ARME LIRE LASS ELESIS ], order
  end

  test "a character dropped where it already is stays there" do
    move @lire, 2
    assert_response :no_content
    assert_equal %w[ ELESIS LIRE ARME LASS ], order
  end

  test "a place is counted on the board, not read from the stored numbers" do
    [ @elesis, @lire, @arme, @lass ].zip([ 10, 20, 30, 40 ]) { |character, position| character.update_columns(position:) }
    move @lass, 2
    assert_equal %w[ ELESIS LASS LIRE ARME ], order
  end

  test "a place that is not on the board is refused and nothing moves" do
    [ 0, 5, -1, "x", "", "2.5", nil ].each do |place|
      move @elesis, place
      assert_response :unprocessable_content, place.inspect
      assert_equal %w[ ELESIS LIRE ARME LASS ], order, place.inspect
    end
  end

  test "moving a character that does not exist is not found" do
    patch position_character_path(0), params: { position: 1 }, as: :turbo_stream
    assert_response :not_found
  end

  test "a move changes nothing but the order" do
    @arme.update!(power_k: 900, dungeons_done: %w[ tod ], titles: %w[ renak ])
    own(@arme, %w[ elmo ])
    move @arme, 1
    @arme.reload
    assert_equal [ 900, %w[ tod ], %w[ renak ], 1 ], [ @arme.power_k, @arme.dungeons_done, @arme.titles, @arme.gear_count ]
  end

  test "each card has a handle that names its character and sends the move" do
    get root_path
    [ @elesis, @lass ].each do |character|
      assert_select "##{dom_id(character, :card)} form[action=?]", position_character_path(character) do
        assert_select "input[name=_method][value=patch]", 1
        assert_select "input[type=hidden][name=position]", 1
        assert_select "button[type=button][aria-label=?]", "Move #{character.name}", 1 do
          assert_select "svg[aria-hidden=true]", 1
        end
      end
    end
  end

  test "the character's page follows the new order" do
    move @lass, 1
    get character_path(@lass)
    assert_select "a[rel=next][href=?]", character_path(@elesis)
    assert_select "a[rel=prev]", 0
  end
end
