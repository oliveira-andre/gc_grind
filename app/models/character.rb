class Character < ApplicationRecord
  has_many :pieces, dependent: :destroy

  scope :ordered, -> { order(:position) }

  validates :name, presence: true, uniqueness: true
  validates :position, numericality: { only_integer: true }
  validates :power_k, numericality: { only_integer: true, in: 0..99_999 }
  validates :frag_infinito, numericality: { only_integer: true, in: 0..999_999 }, allow_nil: true
  validates :tier, inclusion: { in: Catalog.tier_keys }

  after_create :create_missing_pieces!

  def create_missing_pieces!
    (Catalog.piece_keys - pieces.pluck(:kind)).each { |kind| pieces.create!(kind:) }
  end

  def dungeon_done?(key)
    dungeons_done.include?(key)
  end

  def title?(key)
    titles.include?(key)
  end

  def toggle_dungeon!(key)
    raise ArgumentError, "unknown dungeon: #{key.inspect}" unless Catalog.dungeon(key)

    toggle_in_list!(:dungeons_done, key)
  end

  def toggle_title!(key)
    raise ArgumentError, "unknown title: #{key.inspect}" unless Catalog.title_keys.include?(key)

    toggle_in_list!(:titles, key)
  end

  def power_label
    "#{power_k}K"
  end

  def previous_character
    Character.where(position: ...position).ordered.last
  end

  def next_character
    Character.where("position > ?", position).ordered.first
  end

  private
    # The lock re-reads the row, so a tick made from a stale copy does not overwrite another one.
    def toggle_in_list!(attribute, key)
      with_lock do
        list = self[attribute]
        added = !list.include?(key)
        update!(attribute => added ? list + [ key ] : list - [ key ])
        added
      end
    end
end
