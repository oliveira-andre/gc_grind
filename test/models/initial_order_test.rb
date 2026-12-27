require "test_helper"

# Putting a profile's board back in the game's order, the one a new profile starts with.
class InitialOrderTest < ActiveSupport::TestCase
  def board(of = profile) = of.characters.ordered.pluck(:name)

  test "puts the characters in the game's order, then the ones the lists do not name in the order they had" do
    %w[ EREB UNO NEWBIE IRIS ELESIS OTHER ARME LIRE ].each.with_index(1) { |name, position| create_character(name:, position:) }
    assert_equal 8, profile.restore_initial_order!
    assert_equal [ %w[ ELESIS LIRE ARME UNO IRIS EREB NEWBIE OTHER ], (1..8).to_a ],
      [ board, profile.characters.ordered.pluck(:position) ]
  end

  test "a whole board that was shuffled is the game's order again" do
    Profile.start("shuffled").then do |shuffled|
      shuffled.characters.ordered.to_a.shuffle(random: Random.new(7)).each { |character| character.insert_at(1) }
      assert_not_equal Catalog.character_names, board(shuffled)
      shuffled.restore_initial_order!
      assert_equal [ Catalog.character_names, (1..25).to_a ], [ board(shuffled), shuffled.characters.ordered.pluck(:position) ]
    end
  end

  test "closes gaps and settles shared places" do
    places = { "LIRE" => 40, "ELESIS" => 40, "EREB" => 7 }
    places.each_key { |name| create_character(name:, position: 1) }
    places.each { |name, position| Character.where(name:).update_all(position:) }
    profile.restore_initial_order!
    assert_equal [ [ "ELESIS", 1 ], [ "LIRE", 2 ], [ "EREB", 3 ] ], profile.characters.ordered.pluck(:name, :position)
  end

  test "changes nothing but the place" do
    uno = create_character(name: "UNO", position: 1, power_k: 1200, tier: "caos", frag_infinito: 3, infinito_3: true,
                           infinite_cycle: true, cristais_missoes: true, dungeons_done: %w[ tod ], titles: %w[ renak ])
    create_character(name: "ELESIS", position: 2)
    own(uno, %w[ elmo cota ])
    set_props(uno, "elmo", %w[ ataque ])
    kept = -> { [ uno.reload.attributes.except("position"), uno.pieces.order(:kind).map(&:attributes) ] }

    before = kept.call
    profile.restore_initial_order!
    assert_equal 2, uno.reload.position
    assert_equal before, kept.call
  end

  test "another profile's board stays as it is" do
    other = Profile.create!(username: "other")
    %w[ EREB ELESIS ].each.with_index(1) do |name, position|
      create_character(name:, position:)
      create_character(name:, position:, profile: other)
    end
    profile.restore_initial_order!
    assert_equal [ %w[ ELESIS EREB ], %w[ EREB ELESIS ] ], [ board, board(other) ]
  end

  test "a board already in the game's order, and an empty one, stay as they are" do
    assert_equal 0, profile.restore_initial_order!
    %w[ ELESIS LIRE ARME ].each.with_index(1) { |name, position| create_character(name:, position:) }
    profile.restore_initial_order!
    assert_equal [ %w[ ELESIS LIRE ARME ], [ 1, 2, 3 ] ], [ board, profile.characters.ordered.pluck(:position) ]
  end
end
