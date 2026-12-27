require "test_helper"

# Two profiles with characters of the same names. Every request is made as the test's own profile.
class ProfileScopeTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier

  setup do
    @other = Profile.create!(username: "other")
    @mine = create_character(name: "ELESIS", position: 1, power_k: 100, dungeons_done: %w[ tod ])
    @my_lire = create_character(name: "LIRE", position: 2)
    @theirs = create_character(name: "ELESIS", position: 1, profile: @other, power_k: 900,
                               dungeons_done: Catalog.dungeon_keys, titles: %w[ renak ])
    @their_lire = create_character(name: "LIRE", position: 2, profile: @other)
    @their_arme = create_character(name: "ARME", position: 3, profile: @other)
    own(@theirs, %w[ elmo ])
    set_props(@theirs, "elmo", %w[ ataque ])
  end

  def their_state
    [ @other.characters.order(:id).map(&:attributes), @other.pieces.order(:id).map(&:attributes) ]
  end

  test "the board shows the profile's own characters and counts only them" do
    get root_path
    assert_equal [ dom_id(@mine, :card), dom_id(@my_lire, :card) ], css_select("[data-board-target=card]").map { |card| card["id"] }
    assert_select "#summary", text: %r{3/4}  # daily dungeons left: two characters, one tick
    assert_select "#summary", text: %r{8/8}  # weekly dungeons left
  end

  test "another profile's character cannot be opened" do
    get character_path(@theirs)
    assert_response :not_found
  end

  test "another profile's characters and pieces cannot be changed" do
    piece = @theirs.pieces.find_by!(kind: "elmo")
    before = their_state

    [ -> { post toggle_dungeon_character_path(@theirs, key: "tod"), as: :turbo_stream },
      -> { post mark_dungeon_characters_path(key: "tod"), params: { ids: [ @theirs.id ], on: false }, as: :turbo_stream },
      -> { post toggle_title_character_path(@theirs, key: "renak"), as: :turbo_stream },
      -> { patch character_path(@theirs), params: { character: { power_k: 1 } }, as: :turbo_stream },
      -> { patch position_character_path(@their_arme), params: { position: 1 }, as: :turbo_stream },
      -> { post toggle_owned_piece_path(piece), as: :turbo_stream },
      -> { post toggle_prop_piece_path(piece, key: "ataque"), as: :turbo_stream } ].each do |request|
      request.call
      assert_response :not_found
    end
    assert_equal before, their_state
  end

  test "a reset clears this profile's dungeons and says how many characters, leaving the other profile's" do
    before = their_state
    post resets_path(scope: "all")
    assert_redirected_to root_path
    follow_redirect!
    assert_select "#flash", text: "All dungeons reset for all 2 characters."
    assert_equal [], @mine.reload.dungeons_done
    assert_equal before, their_state
  end

  test "the reset buttons ask about this profile's characters" do
    get root_path
    assert_select ".resets form[data-turbo-confirm*=?]", "for all 2 characters?", 3
  end

  test "a card is moved among this profile's cards, and the other profile's order stays" do
    patch position_character_path(@my_lire), params: { position: 1 }, as: :turbo_stream
    assert_response :no_content
    assert_equal %w[ LIRE ELESIS ], profile.characters.ordered.pluck(:name)
    assert_equal %w[ ELESIS LIRE ARME ], @other.characters.ordered.pluck(:name)

    patch position_character_path(@mine), params: { position: 3 }, as: :turbo_stream # the other board has three places
    assert_response :unprocessable_content
  end

  test "the neighbours on a character's page are the profile's own" do
    get character_path(@my_lire)
    assert_select "a[rel=prev][href=?]", character_path(@mine)
    assert_select "a[rel=next]", 0
  end

  test "logged in as the other profile, the same pages show its characters" do
    log_in @other
    get root_path
    assert_equal %w[ ELESIS LIRE ARME ], css_select("[data-board-target=card] h2").map { |heading| heading.text.strip }
    assert_select "##{dom_id(@theirs, :card)} .card-power", text: "900K"
    get character_path(@mine)
    assert_response :not_found
  end
end
