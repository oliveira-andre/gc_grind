# Puts the characters in the order of the wiki's character list, which is the order they came to the game in, with
# Ereb (the newest, not on that list yet) last. Characters the list does not name follow, in the order they had.
# Nothing but the position changes.
class OrderCharactersAsOnTheWiki < ActiveRecord::Migration[8.1]
  ORDER = %w[ ELESIS LIRE ARME LASS RYAN RONAN AMY JIN SIEGHART MARI DIO ZERO REY LUPUS LIN AZIN HOLY EDEL VEIGAS
              UNO DECANE AI KALLIA IRIS EREB ].freeze

  def up
    names = ORDER.map { |name| connection.quote(name) }.join(", ")

    execute <<~SQL
      UPDATE characters
      SET position = ranked.place
      FROM (
        SELECT id, ROW_NUMBER() OVER (
          ORDER BY COALESCE(array_position(ARRAY[#{names}]::varchar[], name), #{ORDER.size + 1}), position, id
        ) AS place
        FROM characters
      ) AS ranked
      WHERE characters.id = ranked.id
    SQL
  end

  # The order the characters had before is not kept anywhere, so they stay as they are.
  def down
  end
end
