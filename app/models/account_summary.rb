# Totals across characters, computed in memory. Callers preload with includes(:pieces).
class AccountSummary
  attr_reader :daily_left, :daily_total, :weekly_left, :weekly_total,
              :props_count, :props_total, :complete_pieces, :pieces_total

  def initialize(characters)
    characters = characters.to_a

    @daily_left = characters.sum { |character| character.dungeons_left(:daily) }
    @daily_total = characters.size * Catalog.dungeons(:daily).size
    @weekly_left = characters.sum { |character| character.dungeons_left(:weekly) }
    @weekly_total = characters.size * Catalog.dungeons(:weekly).size
    @props_count = characters.sum(&:props_count)
    @props_total = characters.sum(&:props_total)
    @complete_pieces = characters.sum(&:complete_pieces_count)
    @pieces_total = characters.size * Catalog.pieces_with_props.size
  end
end
