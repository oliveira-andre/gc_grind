class Piece < ApplicationRecord
  belongs_to :character

  validates :kind, inclusion: { in: Catalog.piece_keys }, uniqueness: { scope: :character_id }
  # Only when the props change: a piece stored with too many can still be owned, and can lose one.
  validate :props_fit, if: :props_changed?

  def label
    Catalog.piece(kind).label
  end

  def applicable_props
    Catalog.props_for(kind)
  end

  def prop?(key)
    props.include?(key)
  end

  # The two ticks set the state given as on, or flip the stored one without it.
  def toggle_owned!(on: nil)
    with_lock do
      update!(owned: on.nil? ? !owned : on)
      owned
    end
  end

  # Raises ActiveRecord::RecordInvalid for one prop more than the piece holds. The check is made on the row as the lock
  # re-reads it, so two ticks at once cannot both get in.
  def toggle_prop!(key, on: nil)
    raise ArgumentError, "#{key.inspect} is not a prop of #{kind}" unless Catalog.prop_keys_for(kind).include?(key)

    toggle_in_list!(:props, key, on:)
  end

  # Never more than the piece holds, whatever is stored: the totals are sums of this.
  def props_count
    [ props_held, props_total ].min
  end

  # How many props the piece holds: what its count is out of.
  def props_total
    Catalog.slots_for(kind)
  end

  def props?
    props_total.positive?
  end

  # Every slot is taken: one more prop is refused until another is unticked.
  def full?
    props_count >= props_total
  end

  def full_message
    "#{label} already holds #{props_total} props, untick one first"
  end

  def complete?
    props? && full?
  end

  private
    def props_held
      (props & Catalog.prop_keys_for(kind)).size
    end

    def props_fit
      errors.add(:base, full_message) if props_held > props_total
    end
end
