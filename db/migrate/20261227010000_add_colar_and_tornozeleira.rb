# Colar and Tornozeleira joined the gear. A character gets a row per piece when it is created, so the ones that already
# exist are given the two rows here: not owned, as a new character's are. Nothing else is touched.
class AddColarAndTornozeleira < ActiveRecord::Migration[8.1]
  KINDS = %w[ colar tornozeleira ].freeze

  def up
    KINDS.each do |kind|
      execute <<~SQL.squish
        INSERT INTO pieces (character_id, kind, created_at, updated_at)
        SELECT id, #{quote(kind)}, NOW(), NOW() FROM characters
        ON CONFLICT (character_id, kind) DO NOTHING
      SQL
    end
  end

  # The rows stay: they hold which of the two pieces a player has. The app skips a piece that is not in its lists, so
  # they are in nobody's way.
  def down
  end
end
