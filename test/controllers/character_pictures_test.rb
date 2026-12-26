require "test_helper"

# test/fixtures/files/assets holds an icon and an artwork for a character named PICTURED, and for no other name.
class CharacterPicturesTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier

  setup do
    @pictured = create_character(name: "PICTURED", position: 1)
    @plain = create_character(name: "PLAIN", position: 2)
  end

  test "a card shows the character's icon, fetched only when it is about to be seen" do
    get root_path
    assert_select "##{dom_id(@pictured, :card)} img[loading=lazy][src*='pictured-icon']", 1
  end

  test "the icon is part of the link that opens the character, and adds nothing to the link's name" do
    get root_path
    assert_select "##{dom_id(@pictured, :card)} h2 a[href=?]", character_path(@pictured), text: "PICTURED" do
      assert_select "img[alt='']", 1
    end
  end

  test "the card of a character with no picture has none" do
    get root_path
    assert_response :success
    assert_select "##{dom_id(@plain, :card)} img", 0
  end

  test "a card that is drawn again after a tick still has its icon" do
    post toggle_dungeon_character_path(@pictured, key: "tod"), as: :turbo_stream
    assert_response :success
    assert_select "img[src*='pictured-icon']", 1
  end

  test "the character's page shows the artwork, fetched only when it is about to be seen" do
    get character_path(@pictured)
    assert_select "main img[loading=lazy][src*='pictured-art']", 1
  end

  test "the page of a character with no picture has none" do
    get character_path(@plain)
    assert_response :success
    assert_select "main img", 0
  end

  test "the app itself serves the pictures its pages point to" do
    get root_path
    icon = css_select("##{dom_id(@pictured, :card)} img").first["src"]
    get character_path(@pictured)
    artwork = css_select("main img").first["src"]

    { icon => "pictured-icon.png", artwork => "pictured-art.png" }.each do |address, file|
      get address
      assert_response :success
      assert_equal "image/png", response.media_type
      assert_equal file_fixture("assets/characters/#{file}").binread, response.body.b
    end
  end
end
