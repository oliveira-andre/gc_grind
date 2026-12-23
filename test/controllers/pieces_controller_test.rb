require "test_helper"

class PiecesControllerTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier

  setup do
    @ereb = create_character
    @elmo = @ereb.pieces.find_by!(kind: "elmo")
    @anel = @ereb.pieces.find_by!(kind: "anel")
  end

  test "the page lists the fifteen pieces in catalog order with the props each can have" do
    get character_path(@ereb)
    assert_equal Catalog::PIECES.map(&:label),
      css_select("##{dom_id(@ereb, :gear)} tbody th[scope=row]").map { |cell| cell.text.strip }
    assert_select "##{dom_id(@elmo)} form[action*='/props/']", 5
    assert_select "##{dom_id(@anel)} form[action*='/props/']", 4
    assert_select "##{dom_id(@anel)} button[title=?]", "Anel: Ataque"
    assert_select "##{dom_id(@anel)} button[title=?]", "Anel: Back Attack", 0
  end

  test "ticking Have" do
    post toggle_owned_piece_path(@elmo), as: :turbo_stream
    assert_response :success
    assert @elmo.reload.owned
    assert_select "turbo-stream[action=replace][target=?]", dom_id(@ereb, :gear)
  end

  test "ticking a prop updates the row and the totals" do
    post toggle_prop_piece_path(@elmo, key: "ataque"), as: :turbo_stream
    assert_response :success
    assert @elmo.reload.prop?("ataque")
    assert_includes response.body, "1/5"
    assert_includes response.body, "1/72"
  end

  test "the heading carries the character's totals" do
    own(@ereb, %w[ elmo anel ])
    set_props(@ereb, "anel", %w[ ataque dano_critico acerto_critico ])
    get character_path(@ereb)
    assert_select "##{dom_id(@ereb, :gear)}", text: /2\/15/
    assert_select "##{dom_id(@ereb, :gear)}", text: /3\/72/
    assert_select "##{dom_id(@anel)}", text: /3\/4/
  end

  test "back attack on anel is refused" do
    post toggle_prop_piece_path(@anel, key: "back_attack"), as: :turbo_stream
    assert_response :not_found
    assert_equal [], @anel.reload.props
  end

  test "a prop that is not in the lists is refused" do
    post toggle_prop_piece_path(@elmo, key: "lifesteal"), as: :turbo_stream
    assert_response :not_found
    assert_equal [], @elmo.reload.props
  end

  test "a piece that does not exist is a 404" do
    post toggle_owned_piece_path(id: 0), as: :turbo_stream
    assert_response :not_found
  end
end
