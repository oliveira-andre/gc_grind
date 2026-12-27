require "test_helper"

class AccountSummaryTest < ActiveSupport::TestCase
  test "totals over all characters" do
    ereb = create_character(name: "EREB", position: 1, dungeons_done: %w[ calnat ilusoes void_123 void_4 ])
    uno = create_character(name: "UNO", position: 2)
    set_props(ereb, "anel", %w[ acerto_critico dano_critico ataque ataque_especial ])
    set_props(uno, "elmo", %w[ ataque ])
    own(uno, %w[ colar tornozeleira ]) # Gear without props: not among the pieces that can be at 100%.

    summary = AccountSummary.new(Character.ordered.includes(:pieces))

    assert_equal [ 3, 4 ], [ summary.daily_left, summary.daily_total ]
    assert_equal [ 5, 8 ], [ summary.weekly_left, summary.weekly_total ]
    assert_equal [ 5, 144 ], [ summary.props_count, summary.props_total ]
    assert_equal [ 1, 30 ], [ summary.complete_pieces, summary.pieces_total ]
  end

  test "no characters gives zeros" do
    summary = AccountSummary.new(Character.none)
    assert_equal [ 0, 0, 0, 0, 0, 0, 0, 0 ],
      [ summary.daily_left, summary.daily_total, summary.weekly_left, summary.weekly_total,
        summary.props_count, summary.props_total, summary.complete_pieces, summary.pieces_total ]
  end
end
