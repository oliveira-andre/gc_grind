# Starting data from the sheet. Safe in every environment and any number of times: it only creates the
# characters that do not exist yet and never changes one that does. CHARACTERS_FILE names another file to read.
file = ENV.fetch("CHARACTERS_FILE") { Rails.root.join("db/seeds/characters.yml") }

# Seeding again cannot correct a misspelled key, so it has to be caught before the character is created.
unknown_keys = lambda do |entry|
  props = entry.fetch("props", {})
  known_pieces, unknown_pieces = (entry.fetch("owned") | props.keys).partition { |kind| Catalog.piece(kind) }

  { "piece" => unknown_pieces,
    "dungeon" => entry.fetch("dungeons_done", []) - Catalog.dungeon_keys,
    "title" => entry.fetch("titles", []) - Catalog.title_keys,
    "tier" => [ entry["tier"] ].compact - Catalog.tier_keys }
    .merge(known_pieces.to_h { |kind| [ "#{kind} prop", props.fetch(kind, []) - Catalog.prop_keys_for(kind) ] })
    .flat_map { |what, keys| keys.map { |key| "#{what} #{key.inspect}" } }
end

# A character that is created goes to the end of the board: on an empty database that is the order of the file, and
# later an order the player has chosen is left alone.
YAML.load_file(file).each do |entry|
  name = entry.fetch("name")
  next if Character.exists?(name:)

  unknown = unknown_keys.call(entry)
  raise "#{name} was not created. Not in app/models/catalog.rb: #{unknown.join(", ")}" if unknown.any?

  owned = entry.fetch("owned")
  props = entry.fetch("props", {})

  Character.transaction do
    character = Character.create!(entry.except("owned", "props"))
    character.pieces.each do |piece|
      piece.update!(owned: owned.include?(piece.kind), props: props.fetch(piece.kind, []))
    end
  end
end
