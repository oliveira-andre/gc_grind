require "test_helper"
require Rails.root.join("db/migrate/20261226010000_order_characters_as_on_the_wiki")

# The migration runs on a database that holds the player's progress, so what it does there is pinned here.
class OrderCharactersAsOnTheWikiTest < ActiveSupport::TestCase
  test "puts the characters in the wiki's order, then the ones it does not name in the order they had" do
    %w[ EREB UNO NEWBIE IRIS ELESIS OTHER ARME LIRE ].each.with_index(1) { |name, position| create_character(name:, position:) }
    migrate
    assert_equal [ %w[ ELESIS LIRE ARME UNO IRIS EREB NEWBIE OTHER ], (1..8).to_a ],
      [ Character.ordered.pluck(:name), Character.ordered.pluck(:position) ]
  end

  test "closes gaps and settles shared places" do
    places = { "LIRE" => 40, "ELESIS" => 40, "EREB" => 7 }
    places.each_key { |name| create_character(name:, position: 1) }
    places.each { |name, position| Character.where(name:).update_all(position:) }
    migrate
    assert_equal [ [ "ELESIS", 1 ], [ "LIRE", 2 ], [ "EREB", 3 ] ], Character.ordered.pluck(:name, :position)
  end

  test "changes nothing but the place" do
    uno = create_character(name: "UNO", position: 1, power_k: 1200, tier: "caos", frag_infinito: 3, infinito_3: true,
                           infinite_cycle: true, cristais_missoes: true, dungeons_done: %w[ tod ], titles: %w[ renak ])
    create_character(name: "ELESIS", position: 2)
    own(uno, %w[ elmo cota ])
    set_props(uno, "elmo", %w[ ataque ])
    kept = -> { [ uno.reload.attributes.except("position"), uno.pieces.order(:kind).map(&:attributes) ] }

    before = kept.call
    migrate
    assert_equal 2, uno.reload.position
    assert_equal before, kept.call
  end

  test "an empty board stays empty" do
    migrate
    assert_equal 0, Character.count
  end

  private
    def migrate
      ActiveRecord::Migration.suppress_messages { OrderCharactersAsOnTheWiki.new.up }
    end
end
