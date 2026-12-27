class Character < ApplicationRecord
  POWER_K_RANGE = 0..99_999
  POWER_K_MESSAGE = "must be a whole number from #{POWER_K_RANGE.min} to #{POWER_K_RANGE.max}"
  FRAG_INFINITO_RANGE = 0..999_999
  FRAG_INFINITO_MESSAGE =
    "must be empty or a whole number from #{FRAG_INFINITO_RANGE.min} to #{FRAG_INFINITO_RANGE.max}"

  belongs_to :profile
  has_many :pieces, dependent: :destroy

  # The order of its profile's board. A new character goes to the end; insert_at moves one and shifts the ones
  # between.
  acts_as_list scope: :profile

  scope :ordered, -> { order(:position) }

  validates :name, presence: true, uniqueness: { scope: :profile_id }
  validates :power_k, numericality: { only_integer: true, in: POWER_K_RANGE, message: POWER_K_MESSAGE }
  validates :frag_infinito, allow_nil: true,
    numericality: { only_integer: true, in: FRAG_INFINITO_RANGE, message: FRAG_INFINITO_MESSAGE }
  # Checked only when it changes, so that a tier stored earlier that has left the lists does not make every other
  # save fail.
  validates :tier, inclusion: { in: Catalog.tier_keys }, if: -> { new_record? || tier_changed? }

  after_create :create_missing_pieces!

  # In one statement: a profile starts with 25 characters of 17 pieces each. The kinds are the lists' own, and the
  # table's index refuses a piece the character already has.
  def create_missing_pieces!
    missing = Catalog.piece_keys - pieces.pluck(:kind)
    return if missing.empty?

    Piece.insert_all!(missing.map { |kind| { character_id: id, kind: } })
    pieces.reset
  end

  def dungeon_done?(key)
    dungeons_done.include?(key)
  end

  def title?(key)
    titles.include?(key)
  end

  # The two ticks set the state given as on, or flip the stored one without it.
  def toggle_dungeon!(key, on: nil)
    raise ArgumentError, "unknown dungeon: #{key.inspect}" unless Catalog.dungeon(key)

    toggle_in_list!(:dungeons_done, key, on:)
  end

  def toggle_title!(key, on: nil)
    raise ArgumentError, "unknown title: #{key.inspect}" unless Catalog.title_keys.include?(key)

    toggle_in_list!(:titles, key, on:)
  end

  def dungeons_left(period = nil)
    dungeons_left_keys(period).size
  end

  # Which ones, in the lists' order: what the board's "Still to do" chips look at.
  def dungeons_left_keys(period = nil)
    Catalog.dungeon_keys(period) - dungeons_done
  end

  # Every gear count goes through here: a stored piece whose kind left the lists has no label or props.
  def ordered_pieces
    by_kind = pieces.index_by(&:kind)
    Catalog.piece_keys.filter_map { |kind| by_kind[kind] }
  end

  def gear_count
    ordered_pieces.count(&:owned?)
  end

  def gear_total
    Catalog::PIECES.size
  end

  def missing_pieces
    ordered_pieces.reject(&:owned?)
  end

  def props_count
    ordered_pieces.sum(&:props_count)
  end

  def props_total
    Catalog.props_per_character
  end

  def complete_pieces_count
    ordered_pieces.count(&:complete?)
  end

  def power_label
    "#{power_k}K"
  end

  def previous_character
    profile.characters.where(position: ...position).ordered.last
  end

  def next_character
    profile.characters.where("position > ?", position).ordered.first
  end
end
