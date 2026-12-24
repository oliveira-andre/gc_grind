module ResetsHelper
  RESET_SPANS = { "daily" => "1d", "weekly" => "1w" }.freeze

  # What a reset button shows beside its icon: how long the dungeons it clears last. Nothing for "all".
  def reset_span(scope)
    RESET_SPANS[scope.to_s]
  end

  def reset_confirmation(scope, count)
    everyone = "for all #{count} characters?"

    case scope.to_s
    when "daily"
      "Reset the daily dungeons (#{dungeon_labels(:daily)}) #{everyone} " \
        "Weekly dungeons, power, gear and props are not affected."
    when "weekly"
      "Reset the weekly dungeons (#{dungeon_labels(:weekly)}) #{everyone} " \
        "Daily dungeons, power, gear and props are not affected."
    when "all"
      "Reset all daily and weekly dungeons #{everyone} Power, gear and props are not affected."
    end
  end

  def reset_notice(scope, count)
    subject = { "daily" => "Daily", "weekly" => "Weekly", "all" => "All" }.fetch(scope.to_s)

    "#{subject} dungeons reset for all #{count} characters."
  end

  private
    def dungeon_labels(period)
      Catalog.dungeons(period).map(&:label).join(", ")
    end
end
