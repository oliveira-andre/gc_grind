# The three resets: the only write to more than one character. It sets dungeons_done and no other column, not even
# updated_at, which is why it goes through update_all.
class DungeonReset
  SCOPES = %w[ daily weekly all ].freeze

  def self.run!(scope)
    scope = scope.to_s
    raise ArgumentError, "unknown reset scope: #{scope.inspect}" unless SCOPES.include?(scope)

    # One UPDATE statement, so every character is reset or none is.
    return Character.update_all(dungeons_done: []) if scope == "all"

    keys = Catalog.dungeon_keys(scope.to_sym)
    return Character.count if keys.empty? # NOT IN an empty list would clear every dungeon.

    Character.update_all([ <<~SQL.squish, keys ])
      dungeons_done = ARRAY(SELECT done FROM unnest(dungeons_done) AS done WHERE done NOT IN (?))
    SQL
  end
end
