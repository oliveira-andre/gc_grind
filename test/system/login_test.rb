require "application_system_test_case"

class LoginSystemTest < ApplicationSystemTestCase
  PHONES = { "a phone" => 390, "a small phone" => 320 }.freeze

  setup do
    @elesis = create_character(name: "ELESIS", position: 1, power_k: 250)
    visit root_path
    assert_selector card(@elesis)
  end

  test "the name on the board leads to the login screen, and nothing opens until a profile is given" do
    click_button "Switch profile"
    assert_selector "#log-in"
    visit root_path
    assert_selector "#log-in"
    assert_no_selector ".board"
    visit character_path(@elesis)
    assert_selector "#log-in"
  end

  test "typing a username, with or without capitals, opens that profile's board" do
    click_button "Switch profile"
    within("#log-in") do
      fill_in "Username", with: "Tester"
      click_button "Log in"
    end
    assert_selector card(@elesis)
    assert_button "Switch profile", exact_text: "tester"
  end

  test "a username nobody has says so, keeps what was typed and opens nothing" do
    click_button "Switch profile"
    within("#log-in") do
      fill_in "Username", with: "nobody"
      click_button "Log in"
      assert_selector "[role=alert]", text: "No profile is named nobody"
      assert_field "Username", with: "nobody"
    end
    assert_no_selector ".board"
  end

  test "a new profile starts with every character and nothing done, apart from the profile there was" do
    click_button "Switch profile"
    within("#new-profile") do
      fill_in "Username", with: "NewBie"
      click_button "Create profile"
    end

    assert_selector "[data-board-target=card]", count: 25, wait: 10 # 25 characters are made and drawn
    assert_button "Switch profile", exact_text: "newbie"
    assert_equal Catalog.character_names, all("[data-board-target=card] h2").map(&:text)
    assert_selector "#summary", text: "50/50"
    assert_no_selector card(@elesis)
    assert_equal 250, @elesis.reload.power_k
  end

  test "a username that is taken makes no profile and says so in the new profile's form" do
    click_button "Switch profile"
    within("#new-profile") do
      fill_in "Username", with: "TESTER"
      click_button "Create profile"
      assert_selector "[role=alert]", text: "Username has already been taken"
      assert_field "Username", with: "tester"
    end
    assert_equal 1, Profile.count
  end

  test "two profiles in one browser each keep their own ticks" do
    friend = Profile.create!(username: "friend")
    theirs = create_character(name: "ELESIS", position: 1, profile: friend)

    within(card(@elesis)) { click_button "TOD" }
    assert_selector "#{card(@elesis)} button[aria-pressed=true]", text: "TOD"

    click_button "Switch profile"
    log_in friend
    assert_selector "#{card(theirs)} button[aria-pressed=false]", text: "TOD"
    assert_no_selector card(@elesis)
    within(card(theirs)) { click_button "Calnat" }
    assert_selector "#{card(theirs)} button[aria-pressed=true]", text: "Calnat"

    click_button "Switch profile"
    log_in
    assert_selector "#{card(@elesis)} button[aria-pressed=true]", text: "TOD"
    assert_selector "#{card(@elesis)} button[aria-pressed=false]", text: "Calnat"
    assert_equal [ %w[ tod ], %w[ calnat ] ], [ @elesis.reload.dungeons_done, theirs.reload.dungeons_done ]
  end

  PHONES.each do |name, width|
    test "the login screen fits #{name}: nothing to scroll sideways, everything big enough to tap" do
      click_button "Switch profile"
      on_a_phone(width:) do
        visit new_session_path
        assert_selector "#log-in"
        assert_equal 0, page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")
        assert_empty page.evaluate_script(<<~JS)
          [ ...document.querySelectorAll("main button, main input:not([type=hidden])") ]
            .map((control) => [ control, control.getBoundingClientRect().height ])
            .filter(([ , height ]) => height < 44)
            .map(([ control, height ]) => `${control.textContent.trim() || control.id} ${height}px`)
        JS
      end
    end
  end

  private
    def card(character) = "##{dom_id(character, :card)}"
end
