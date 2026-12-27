module Catalog
  Dungeon = Data.define(:key, :label, :period)        # period: :daily or :weekly
  Piece   = Data.define(:key, :label, :without_props) # prop keys that do not exist on this piece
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
    [ "elmo", "Elmo" ],
    [ "cota", "Cota" ],
    [ "calca", "Calça" ],
    [ "luva", "Luva" ],
    [ "bota", "Bota" ],
    [ "capa", "Capa" ],
    [ "arma", "Arma" ],
    [ "diadema", "Diadema" ],
    [ "mascara", "Máscara" ],
    [ "asas", "Asas" ],
    [ "facas", "Facas" ],
    [ "escudo", "Escudo" ],
    [ "anel", "Anel", [ "back_attack" ] ],
    [ "brinco", "Brinco", [ "back_attack" ] ],
    [ "piercing", "Piercing", [ "back_attack" ] ]
  ].map { |key, label, without_props = []| Piece.new(key:, label:, without_props: without_props.freeze) }.freeze

  PROPS = [
    [ "acerto_critico", "Acerto Crítico" ],
    [ "dano_critico", "Dano Crítico" ],
    [ "ataque", "Ataque" ],
    [ "ataque_especial", "Ataque Especial" ],
    [ "back_attack", "Back Attack" ]
  ].map { |key, label| Entry.new(key:, label:) }.freeze

  TITLES = [
    [ "renak", "Renak" ],
    [ "incubadora", "Incubadora" ],
    [ "harkyon", "Harkyon" ],
    [ "vazio_1", "Vazio 1" ]
  ].map { |key, label| Entry.new(key:, label:) }.freeze

  TIERS = [
    [ "falta", "Falta" ],
    [ "lendario", "Lendário" ],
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

  def self.props_for(piece_key)
    piece = piece(piece_key)
    return [] unless piece

    PROPS.reject { |prop| piece.without_props.include?(prop.key) }
  end

  def self.prop_keys_for(piece_key)
    props_for(piece_key).map(&:key)
  end

  def self.props_per_character
    piece_keys.sum { |key| props_for(key).size }
  end

  def self.title_keys
    TITLES.map(&:key)
  end

  def self.tier_keys
    TIERS.map(&:key)
  end
end
