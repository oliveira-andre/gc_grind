# Starting data from the sheet, for the player's own profile. Safe in every environment and any number of times: it
# only creates what does not exist yet (the profile, its characters) and never changes what does. Other profiles are
# not touched. CHARACTERS_FILE names another file to read.
file = ENV.fetch("CHARACTERS_FILE") { Rails.root.join("db/seeds/characters.yml") }
owner = Profile.find_or_create_by!(username: "b1gb0ss")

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
  next if owner.characters.exists?(name:)

  unknown = unknown_keys.call(entry)
  raise "#{name} was not created. Not in app/models/catalog.rb: #{unknown.join(", ")}" if unknown.any?

  owned = entry.fetch("owned")
  props = entry.fetch("props", {})

  overfull = props.select { |kind, keys| keys.size > Catalog.slots_for(kind) }.keys
  raise "#{name} was not created. More props than the piece holds: #{overfull.join(", ")}" if overfull.any?

  Character.transaction do
    character = owner.characters.create!(entry.except("owned", "props"))
    character.pieces.each do |piece|
      piece.update!(owned: owned.include?(piece.kind), props: props.fetch(piece.kind, []))
    end
  end
end

# A character of the game that the file does not list is on the board all the same, with nothing done.
owner.add_missing_characters!
