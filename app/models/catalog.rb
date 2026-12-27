module Catalog
  Dungeon = Data.define(:key, :label, :period)        # period: :daily or :weekly
  # slots: how many props the piece holds, 0 for a piece without props. It is one fewer than the props it can choose
  # from, so a piece is at 100% with every slot taken, whichever props took them. without_props: prop keys it cannot
  # have.
  Piece   = Data.define(:key, :label, :slots, :without_props)
  Entry   = Data.define(:key, :label)                 # props, titles, tiers

  PERIODS = %i[ daily weekly ].freeze

  # Every character of the game, in the order of the wiki's list (the order they came to the game in), newest last.
  # A new profile starts with all of them.
  CHARACTERS = %w[ ELESIS LIRE ARME LASS RYAN RONAN AMY JIN SIEGHART MARI DIO ZERO REY LUPUS LIN AZIN HOLY EDEL VEIGAS
                   UNO DECANE AI KALLIA IRIS EREB ].freeze

  DUNGEONS = [
    [ "tod", "TOD", :daily ],
    [ "calnat", "Calnat", :daily ],
    [ "abissal", "Abissal", :weekly ],
    [ "ilusoes", "Ilusões", :weekly ],
    [ "void_123", "Void 1/2/3", :weekly ],
    [ "void_4", "Void 4", :weekly ]
  ].map { |key, label, period| Dungeon.new(key:, label:, period:) }.freeze

  PIECES = [
    [ "elmo", "Elmo", 5 ],
    [ "cota", "Cota", 5 ],
    [ "calca", "Calça", 5 ],
    [ "luva", "Luva", 5 ],
    [ "bota", "Bota", 5 ],
    [ "capa", "Capa", 5 ],
    [ "arma", "Arma", 5 ],
    [ "diadema", "Diadema", 5 ],
    [ "mascara", "Máscara", 5 ],
    [ "asas", "Asas", 5 ],
    [ "facas", "Facas", 5 ],
    [ "escudo", "Escudo", 5 ],
    [ "anel", "Anel", 4, [ "back_attack" ] ],
    [ "brinco", "Brinco", 4, [ "back_attack" ] ],
    [ "piercing", "Piercing", 4, [ "back_attack" ] ],
    [ "colar", "Colar", 0 ],
    [ "tornozeleira", "Tornozeleira", 0 ]
  ].map { |key, label, slots, without_props = []| Piece.new(key:, label:, slots:, without_props: without_props.freeze) }
   .freeze

  PROPS = [
    [ "acerto_critico", "Acerto Crítico" ],
    [ "dano_critico", "Dano Crítico" ],
    [ "ataque", "Ataque" ],
    [ "ataque_especial", "Ataque Especial" ],
    [ "back_attack", "Back Attack" ],
    [ "mp", "MP" ]
  ].map { |key, label| Entry.new(key:, label:) }.freeze

  TITLES = [
    [ "renak", "Renak" ],
    [ "incubadora", "Incubadora" ],
    [ "harkyon", "Harkyon" ],
    [ "vazio_1", "Vazio 1" ]
  ].map { |key, label| Entry.new(key:, label:) }.freeze

  TIERS = [
    [ "falta", "Falta" ],
    [ "em_progresso", "Em progresso" ],
    [ "epicos", "Épicos" ],
    [ "dimensional", "Dimensional" ],
    [ "caos", "Caos" ]
  ].map { |key, label| Entry.new(key:, label:) }.freeze

  def self.character_names
    CHARACTERS
  end

  def self.dungeons(period = nil)
    period ? DUNGEONS.select { |dungeon| dungeon.period == period } : DUNGEONS
  end

  def self.dungeon_keys(period = nil)
    dungeons(period).map(&:key)
  end

  def self.dungeon(key)
    DUNGEONS.find { |dungeon| dungeon.key == key }
  end

  def self.piece(key)
    PIECES.find { |piece| piece.key == key }
  end

  def self.piece_keys
    PIECES.map(&:key)
  end

  def self.pieces_with_props
    PIECES.select { |piece| piece.slots.positive? }
  end

  def self.slots_for(piece_key)
    piece(piece_key)&.slots.to_i
  end

  def self.props_for(piece_key)
    piece = piece(piece_key)
    return [] unless piece&.slots&.positive?

    PROPS.reject { |prop| piece.without_props.include?(prop.key) }
  end

  def self.prop_keys_for(piece_key)
    props_for(piece_key).map(&:key)
  end

  def self.props_per_character
    PIECES.sum(&:slots)
  end

  def self.title_keys
    TITLES.map(&:key)
  end

  def self.tier_keys
    TIERS.map(&:key)
  end
end
