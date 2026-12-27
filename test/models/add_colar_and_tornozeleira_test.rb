require "test_helper"
require Rails.root.join("db/migrate/20261227010000_add_colar_and_tornozeleira")

# The migration runs on a database that holds the player's progress, so what it does there is pinned here.
class AddColarAndTornozeleiraTest < ActiveSupport::TestCase
  NEW_KINDS = %w[ colar tornozeleira ].freeze

  setup do
    @uno = create_character(name: "UNO", position: 1, power_k: 1200, dungeons_done: %w[ tod ])
    @friends = create_character(name: "UNO", position: 1, profile: Profile.create!(username: "friend"))
    own(@uno, %w[ elmo anel ])
    set_props(@uno, "elmo", %w[ ataque ])
    Piece.where(kind: NEW_KINDS).delete_all # The characters as they were before the two pieces existed.
  end

  test "every character of every profile gets the two pieces, not owned and without props" do
    migrate
    [ @uno, @friends ].each do |character|
      assert_equal Catalog.piece_keys.sort, character.pieces.reload.pluck(:kind).sort
      assert_equal [ [ false, [] ] ], character.pieces.where(kind: NEW_KINDS).pluck(:owned, :props).uniq
    end
  end

  test "changes nothing that was there" do
    kept = -> { [ Character.order(:id).map(&:attributes), Piece.where.not(kind: NEW_KINDS).order(:id).map(&:attributes) ] }
    before = kept.call
    migrate
    assert_equal before, kept.call
  end

  test "a character that already has one of them keeps it as it is, and a second run adds nothing" do
    colar = @uno.pieces.create!(kind: "colar", owned: true)
    migrate
    assert_equal [ colar.id, true ], @uno.pieces.where(kind: "colar").pick(:id, :owned)
    assert_no_difference -> { Piece.count } do
      migrate
    end
    assert_equal 2 * Catalog.piece_keys.size, Piece.count
  end

  test "an empty database stays empty" do
    Piece.delete_all
    Character.delete_all
    migrate
    assert_equal 0, Piece.count
  end

  private
    def migrate
      ActiveRecord::Migration.suppress_messages { AddColarAndTornozeleira.new.up }
    end
end
