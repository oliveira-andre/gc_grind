require "test_helper"

# One dungeon marked done, or not done, for several characters at once.
class BatchTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier

  setup do
    @ereb = create_character(name: "EREB", position: 1, power_k: 750, dungeons_done: %w[ calnat ])
    @uno = create_character(name: "UNO", position: 2, dungeons_done: %w[ void_4 ])
    @mari = create_character(name: "MARI", position: 3)
  end

  def done = [ @ereb, @uno, @mari ].map { |character| character.reload.dungeons_done.sort }

  def mark(key, ids, on:, **options)
    post mark_dungeon_characters_path(key:), params: { ids:, on: }.compact, **{ as: :turbo_stream }.merge(options)
  end

  test "the board has the strip to tick for several: everyone to choose from, then every dungeon" do
    get root_path
    assert_select "details.batch:not([open])" do
      assert_select "summary", text: "Tick for several"
      assert_equal %w[ EREB UNO MARI ], css_select(".batch-who button").map { |button| button.text.strip }
      assert_select ".batch-who button[type=button][aria-pressed=false]", 3
      assert_equal [ @ereb, @uno, @mari ].map { |character| [ character.id.to_s, dom_id(character, :card) ] },
        css_select(".batch-who button").map { |button| [ button["data-id"], button["data-card"] ] }
      assert_select "button[type=button]", text: "Select all", count: 1
      assert_select "button[type=button][hidden]", text: "Clear", count: 1
      assert_equal Catalog.dungeons.map(&:label), css_select(".batch-dungeons button").map { |button| button.text.strip }
      Catalog.dungeons.each do |dungeon|
        assert_select "form[action=?][method=post]", mark_dungeon_characters_path(key: dungeon.key) do
          assert_select "button.chip[disabled][aria-pressed=false][data-dungeon=?]", dungeon.key, text: dungeon.label
          assert_select "input[type=hidden][name=on][value=true]"
        end
      end
    end
  end

  test "marks the dungeon done for the characters given and for nobody else" do
    mark "tod", [ @ereb.id, @mari.id ], on: true
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_equal [ %w[ calnat tod ], %w[ void_4 ], %w[ tod ] ], done
    [ @ereb, @mari ].each { |character| assert_select "turbo-stream[action=replace][method=morph][target=?]", dom_id(character, :card) }
    assert_select "turbo-stream[target=?]", dom_id(@uno, :card), 0
    assert_select "turbo-stream[action=replace][target=summary]"
    assert_includes response.body, "Daily left <strong>3/6</strong>"
  end

  test "marking done what is done already changes nothing about it, and the other ticks stay" do
    mark "calnat", [ @ereb.id, @mari.id, @uno.id ], on: true
    assert_response :success
    assert_equal [ %w[ calnat ], %w[ calnat void_4 ], %w[ calnat ] ], done
  end

  test "marks the dungeon not done for the characters given" do
    @mari.update!(dungeons_done: %w[ calnat tod ])
    mark "calnat", [ @ereb.id, @mari.id, @uno.id ], on: false
    assert_response :success
    assert_equal [ [], %w[ void_4 ], %w[ tod ] ], done
  end

  test "a character given twice is marked once" do
    mark "tod", [ @mari.id, @mari.id ], on: true
    assert_response :success
    assert_equal %w[ tod ], @mari.reload.dungeons_done
  end

  test "it has to say done or not done" do
    mark "tod", [ @ereb.id ], on: nil
    assert_response :unprocessable_content
    assert_equal [ %w[ calnat ], %w[ void_4 ], [] ], done
  end

  test "it has to say for whom" do
    [ [], nil, [ "" ] ].each do |ids|
      mark "tod", ids, on: true
      assert_response :unprocessable_content
    end
    assert_equal [ %w[ calnat ], %w[ void_4 ], [] ], done
  end

  test "a dungeon that is not in the lists is not found" do
    mark "void_9", [ @ereb.id ], on: true
    assert_response :not_found
    assert_equal [ %w[ calnat ], %w[ void_4 ], [] ], done
  end

  test "with a character that does not exist, or is another profile's, nobody is marked" do
    theirs = create_character(name: "EREB", position: 1, profile: Profile.create!(username: "other"))
    [ 0, "abc", theirs.id ].each do |stranger|
      mark "tod", [ @ereb.id, stranger, @mari.id ], on: true
      assert_response :not_found
    end
    assert_equal [ %w[ calnat ], %w[ void_4 ], [] ], done
    assert_equal [], theirs.reload.dungeons_done
  end

  test "without Turbo it goes back to the board" do
    mark "tod", [ @ereb.id, @mari.id ], on: true, as: nil
    assert_redirected_to root_path
    assert_equal [ %w[ calnat tod ], %w[ void_4 ], %w[ tod ] ], done
  end
end
