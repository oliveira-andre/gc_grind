module GearHelper
  # How many props a piece holds, read from the lists: the number most pieces share, then the ones that differ.
  def props_rule
    usual, *others = Catalog.pieces_with_props.group_by(&:slots).sort_by { |_, pieces| -pieces.size }
    exceptions = others.map { |slots, pieces| "#{slots} on #{pieces.map(&:label).to_sentence(last_word_connector: " and ")}" }
    holds = "A piece holds up to #{usual.first} props"
    holds += " (#{exceptions.to_sentence(last_word_connector: " and ")})" if exceptions.any?

    "#{holds}: with that many it is at 100%. To pick another, untick one first."
  end
end
