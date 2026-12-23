require "test_helper"

class SeedsTest < ActiveSupport::TestCase
  NAMES = %w[ EREB UNO IRIS KALLIA MARI VEIGAS AI DECANE ELESIS LIRE ARME SIEGHART JIN LASS DIO ZERO LUPUS
              HOLY REY AMY RONAN RYAN AZIN LIN EDEL ].freeze

  setup { Rails.application.load_seed }

  def find(name) = Character.includes(:pieces).find_by!(name: name)

  test "imports the 25 characters in sheet order, each with 15 pieces" do
    assert_equal NAMES, Character.ordered.pluck(:name)
    assert_equal 375, Piece.count
  end

  test "power" do
    assert_equal [ 750, 1200, 1250, 150, 450 ], %w[ EREB UNO MARI KALLIA EDEL ].map { |name| find(name).power_k }
  end

  test "dungeons" do
    assert_equal %w[ calnat ilusoes void_123 void_4 ], find("EREB").dungeons_done.sort
    assert_equal %w[ calnat void_123 ], find("MARI").dungeons_done.sort
    assert_equal %w[ calnat ], find("HOLY").dungeons_done
    assert_equal [], find("IRIS").dungeons_done
  end

  test "account totals match the sheet" do
    summary = AccountSummary.new(Character.ordered.includes(:pieces))
    assert_equal [ 44, 50 ], [ summary.daily_left, summary.daily_total ]
    assert_equal [ 65, 75 ], [ summary.weekly_left, summary.weekly_total ]
    assert_equal [ 242, 1800 ], [ summary.props_count, summary.props_total ]
    assert_equal [ 29, 375 ], [ summary.complete_pieces, summary.pieces_total ]
  end

  test "props are imported for six characters only" do
    assert_equal [ 45, 66, 39, 31, 28, 33 ],
      %w[ UNO EREB IRIS KALLIA MARI VEIGAS ].map { |name| find(name).props_count }
    assert_equal [ 0, 0, 0 ], %w[ AI DIO SIEGHART ].map { |name| find(name).props_count }
  end

  test "gear" do
    assert_equal 13, find("EREB").gear_count
    assert_equal %w[ Máscara Asas ], find("EREB").missing_pieces.map(&:label)
    assert_equal [ 15, 3, 2 ], %w[ UNO SIEGHART RYAN ].map { |name| find(name).gear_count }
  end

  test "kept trackers" do
    assert_equal %w[ caos caos falta falta ], %w[ EREB MARI HOLY IRIS ].map { |name| find(name).tier }
    assert_equal [ true, true, false ], %w[ EREB HOLY IRIS ].map { |name| find(name).infinito_3 }
    assert_equal %w[ renak vazio_1 ], find("UNO").titles.sort
    assert_equal %w[ vazio_1 ], find("EREB").titles
    assert Character.all.all?(&:cristais_missoes)
    assert Character.all.all? { |character| character.frag_infinito.nil? }
  end

  test "seeding again changes nothing and never overwrites progress" do
    ereb = find("EREB")
    ereb.update!(power_k: 999)
    ereb.toggle_dungeon!("tod")
    ereb.pieces.find_by!(kind: "mascara").toggle_owned!

    Rails.application.load_seed

    assert_equal [ 25, 375 ], [ Character.count, Piece.count ]
    ereb = find("EREB")
    assert_equal 999, ereb.power_k
    assert ereb.dungeon_done?("tod")
    assert ereb.pieces.find_by!(kind: "mascara").owned
  end

  test "a character missing from the database is added without touching the others" do
    find("EDEL").destroy
    find("EREB").update!(power_k: 999)
    Rails.application.load_seed
    assert_equal [ 25, 999, 25 ], [ Character.count, find("EREB").power_k, find("EDEL").position ]
  end
end
