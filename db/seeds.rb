# Starting data from the sheet. Safe in every environment and any number of times: it only creates the
# characters that do not exist yet and never changes one that does.
YAML.load_file(Rails.root.join("db/seeds/characters.yml")).each.with_index(1) do |entry, position|
  next if Character.exists?(name: entry.fetch("name"))

  owned = entry.fetch("owned")
  props = entry.fetch("props", {})

  Character.transaction do
    character = Character.create!(entry.except("owned", "props").merge(position:))
    character.pieces.each do |piece|
      piece.update!(owned: owned.include?(piece.kind), props: props.fetch(piece.kind, []))
    end
  end
end
