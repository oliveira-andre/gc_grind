require "test_helper"

class PiecesControllerTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier

  BEST_FIVE = %w[ acerto_critico dano_critico ataque ataque_especial back_attack ].freeze

  setup do
    @ereb = create_character
    @elmo = @ereb.pieces.find_by!(kind: "elmo")
    @anel = @ereb.pieces.find_by!(kind: "anel")
  end

  test "colar and tornozeleira have a Have tick and nothing else" do
    get character_path(@ereb)
    colar, tornozeleira = %w[ colar tornozeleira ].map { |kind| @ereb.pieces.find_by!(kind:) }
    [ colar, tornozeleira ].each do |piece|
      assert_select "##{dom_id(piece)} form[action$='/owned/toggle']", 1
      assert_select "##{dom_id(piece)} form[action*='/props/']", 0
      assert_select "##{dom_id(piece)} .piece-count", text: "—"
    end
    assert_select "button[title=?][aria-pressed=false]", "Colar: Have"
    assert_select "button[title=?][aria-pressed=false]", "Tornozeleira: Have"

    post toggle_owned_piece_path(colar), as: :turbo_stream
    assert_response :success
    assert colar.reload.owned
    assert_includes response.body, "1/17"
    assert_includes response.body, "0/72"
    assert_select "##{dom_id(colar)}.piece-complete", 0

    post toggle_prop_piece_path(colar, key: "ataque"), as: :turbo_stream
    assert_response :not_found
    assert_equal [], colar.reload.props
  end

  test "the page lists the seventeen pieces in catalog order with the props each can have" do
    get character_path(@ereb)
    assert_equal Catalog::PIECES.map(&:label),
      css_select("##{dom_id(@ereb, :gear)} tbody th[scope=row]").map { |cell| cell.text.strip }
    assert_select "##{dom_id(@elmo)} form[action*='/props/']", 6
    assert_select "##{dom_id(@anel)} form[action*='/props/']", 5
    assert_select "##{dom_id(@anel)} button[title=?]", "Anel: Ataque"
    assert_select "##{dom_id(@anel)} button[title=?]", "Anel: MP"
    assert_select "##{dom_id(@anel)} button[title=?]", "Anel: Back Attack", 0
    assert_equal [ "Piece", "Have", "Acerto Crítico", "Dano Crítico", "Ataque", "Ataque Especial", "Back Attack", "MP", "Props" ],
      css_select("##{dom_id(@ereb, :gear)} thead th").map { |cell| cell.text.strip }
    assert_select "##{dom_id(@ereb, :gear)} button[disabled]", 0
  end

  test "the gear says how many props a piece holds" do
    get character_path(@ereb)
    assert_select "##{dom_id(@ereb, :gear)} .gear-rule",
      text: "A piece holds up to 5 props (4 on Anel, Brinco and Piercing): with that many it is at 100%. " \
            "To pick another, untick one first."
  end

  test "MP is ticked like any prop" do
    post toggle_prop_piece_path(@anel, key: "mp"), as: :turbo_stream
    assert_response :success
    assert_equal %w[ mp ], @anel.reload.props
    assert_includes response.body, "1/4"
    assert_includes response.body, "1/72"
  end

  test "a piece that holds all it can is at 100% and the prop left over cannot be ticked" do
    set_props(@ereb, "elmo", BEST_FIVE)
    set_props(@ereb, "anel", %w[ acerto_critico dano_critico ataque mp ])
    get character_path(@ereb)
    assert_select "##{dom_id(@elmo)}.piece-complete .piece-count", text: "5/5"
    assert_select "##{dom_id(@anel)}.piece-complete .piece-count", text: "4/4"
    assert_select "##{dom_id(@ereb, :gear)}", text: /9\/72/
    assert_select "##{dom_id(@ereb, :gear)} button[disabled]", 2
    assert_select "##{dom_id(@elmo)} button[disabled][aria-pressed=false][aria-label=?][title=?]", "Elmo: MP",
                  "Elmo: MP. Elmo already holds 5 props, untick one first."
    assert_select "##{dom_id(@anel)} button[disabled][aria-pressed=false][aria-label=?][title=?]", "Anel: Ataque Especial",
                  "Anel: Ataque Especial. Anel already holds 4 props, untick one first."
    assert_select "##{dom_id(@elmo)} button[aria-pressed=true]:not([disabled])", 5
  end

  test "a tick for one prop too many is refused, says why and shows what is stored" do
    set_props(@ereb, "elmo", BEST_FIVE)
    post toggle_prop_piece_path(@elmo, key: "mp"), params: { on: true }, as: :turbo_stream
    assert_response :unprocessable_content
    assert_equal BEST_FIVE, @elmo.reload.props
    assert_select "turbo-stream[action=replace][target=?]", dom_id(@ereb, :gear)
    assert_includes response.body, "Not saved: Elmo already holds 5 props, untick one first."
    assert_includes response.body, "<strong>5/72</strong>"
    assert_includes response.body, ">5/5</td>"
  end

  test "the refusal is gone after the next tick that is saved" do
    set_props(@ereb, "elmo", BEST_FIVE)
    post toggle_prop_piece_path(@elmo, key: "mp"), params: { on: true }, as: :turbo_stream
    post toggle_prop_piece_path(@elmo, key: "back_attack"), params: { on: false }, as: :turbo_stream
    assert_response :success
    assert_not_includes response.body, "Not saved"
    post toggle_prop_piece_path(@elmo, key: "mp"), params: { on: true }, as: :turbo_stream
    assert_response :success
    assert_equal (BEST_FIVE - %w[ back_attack ] + %w[ mp ]).sort, @elmo.reload.props.sort
    assert_includes response.body, "5/5"
  end

  test "without Turbo a refused tick goes back to the page with the reason" do
    set_props(@ereb, "elmo", BEST_FIVE)
    post toggle_prop_piece_path(@elmo, key: "mp"), params: { on: true }
    assert_redirected_to character_path(@ereb)
    follow_redirect!
    assert_select "#flash", text: "Not saved: Elmo already holds 5 props, untick one first."
    assert_equal BEST_FIVE, @elmo.reload.props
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

  test "ticks that say what they want are set, not flipped" do
    { "true" => [ true, %w[ ataque ] ], "false" => [ false, [] ] }.each do |on, stored|
      2.times do
        post toggle_owned_piece_path(@elmo), params: { on: }, as: :turbo_stream
        assert_response :success
        post toggle_prop_piece_path(@elmo, key: "ataque"), params: { on: }, as: :turbo_stream
        assert_response :success
      end
      assert_equal stored, [ @elmo.reload.owned, @elmo.props ]
    end
  end

  test "each button asks for the opposite of what it shows" do
    own(@ereb, %w[ elmo ])
    set_props(@ereb, "elmo", %w[ ataque ])
    get character_path(@ereb)
    assert_select "##{dom_id(@elmo)}" do
      assert_select "form[action$='/owned/toggle'] input[name=on][value=false]"
      assert_select "form[action$='/ataque/toggle'] input[name=on][value=false]"
      assert_select "form[action$='/dano_critico/toggle'] input[name=on][value=true]"
    end
    assert_select "##{dom_id(@anel)} form[action$='/owned/toggle'] input[name=on][value=true]"
  end

  test "the heading carries the character's totals" do
    own(@ereb, %w[ elmo anel ])
    set_props(@ereb, "anel", %w[ ataque dano_critico acerto_critico ])
    get character_path(@ereb)
    assert_select "##{dom_id(@ereb, :gear)}", text: /2\/17/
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
