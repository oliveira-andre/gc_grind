require "test_helper"

class LoginTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier

  setup do
    @elesis = create_character(name: "ELESIS", position: 1, power_k: 250, dungeons_done: %w[ tod ])
    log_out
  end

  test "without a profile every page leads to the login screen" do
    [ root_path, character_path(@elesis), new_import_path ].each do |page|
      get page
      assert_redirected_to new_session_path, page
    end
  end

  test "without a profile nothing can be changed" do
    piece = @elesis.pieces.first
    before = [ @elesis.attributes, piece.attributes ]

    [ -> { post toggle_dungeon_character_path(@elesis, key: "calnat"), as: :turbo_stream },
      -> { post mark_dungeon_characters_path(key: "calnat"), params: { ids: [ @elesis.id ], on: true }, as: :turbo_stream },
      -> { post toggle_title_character_path(@elesis, key: "renak"), as: :turbo_stream },
      -> { patch character_path(@elesis), params: { character: { power_k: 999 } }, as: :turbo_stream },
      -> { patch position_character_path(@elesis), params: { position: 1 }, as: :turbo_stream },
      -> { post initial_order_characters_path },
      -> { post import_path, params: { file: "x" } },
      -> { post apply_import_path, params: { reading: "x" } },
      -> { post toggle_owned_piece_path(piece), as: :turbo_stream },
      -> { post toggle_prop_piece_path(piece, key: "ataque"), as: :turbo_stream },
      -> { post resets_path(scope: "all") } ].each do |request|
      request.call
      assert_redirected_to new_session_path
    end
    assert_equal before, [ @elesis.reload.attributes, piece.reload.attributes ]
  end

  test "the login screen has one form to log in and one to make a new profile, each asking for a username only" do
    get new_session_path
    assert_response :success
    assert_select "form[action=?]", session_path do
      assert_select "input[type=text][name=username][required]", 1
      assert_select "button[type=submit]", text: "Log in", count: 1
    end
    assert_select "form[action=?]", profiles_path do
      assert_select "input[type=text][name='profile[username]'][required]", 1
      assert_select "button[type=submit]", text: "Create profile", count: 1
    end
    assert_select "input[type=password]", 0
  end

  test "logging in with a username opens that profile's board, however the name is typed" do
    post session_path, params: { username: "  TeSTer " }
    assert_redirected_to root_path
    follow_redirect!
    assert_select "##{dom_id(@elesis, :card)}"
  end

  test "the browser stays logged in until the profile is switched" do
    log_in
    assert_operator cookies.get_cookie("profile_id").expires, :>, 1.year.from_now
    assert cookies.get_cookie("profile_id").http_only?
  end

  test "a username nobody has is refused with a message, and no profile is made for it" do
    assert_no_difference -> { Profile.count } do
      post session_path, params: { username: "Nobody" }
    end
    assert_response :unprocessable_content
    assert_select "#log-in [role=alert]", text: /No profile is named nobody/
    assert_select "#log-in input[name=username][value=nobody]"
    get root_path
    assert_redirected_to new_session_path
  end

  test "logging in without typing a name asks for one" do
    [ "", "   ", nil ].each do |username|
      post session_path, params: { username: }
      assert_response :unprocessable_content, username.inspect
      assert_select "#log-in [role=alert]", text: /Type the username/
    end
  end

  test "a new profile is logged in and starts with every character, none of them another profile's" do
    post profiles_path, params: { profile: { username: " NewBie " } }
    assert_redirected_to root_path
    follow_redirect!

    newbie = Profile.named("newbie")
    assert_equal Catalog.character_names, css_select("[data-board-target=card] h2").map { |heading| heading.text.strip }
    assert_select "##{dom_id(newbie.characters.find_by!(name: "ELESIS"), :card)} .card-power", text: "0K"
    assert_select "##{dom_id(@elesis, :card)}", 0
    assert_equal 250, @elesis.reload.power_k
  end

  test "a username that is taken or not allowed makes no profile and says why" do
    { "TESTER" => "Username has already been taken",
      "big boss" => "Username can only have letters, numbers, dots, dashes and underscores",
      "" => "Username can't be blank",
      "a" * 31 => "Username is too long (maximum is 30 characters)" }.each do |username, reason|
      assert_no_difference [ -> { Profile.count }, -> { Character.count } ] do
        post profiles_path, params: { profile: { username: } }
      end
      assert_response :unprocessable_content, username
      assert_select "#new-profile [role=alert]", text: reason
      get root_path
      assert_redirected_to new_session_path, username
    end
  end

  test "logging out leads to the login screen and closes the board" do
    log_in
    delete session_path
    assert_redirected_to new_session_path
    get root_path
    assert_redirected_to new_session_path
  end

  test "the board says whose it is and has the way to another profile" do
    log_in
    get root_path
    assert_select ".top-bar form[action=?]", session_path do
      assert_select "input[name=_method][value=delete]", 1
      assert_select "button[title='Switch profile'][aria-label='Switch profile (now tester)']", text: "tester", count: 1
    end
  end

  test "a profile that no longer exists is logged out" do
    log_in
    profile.destroy!
    get root_path
    assert_redirected_to new_session_path
  end
end
