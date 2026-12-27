class Piece < ApplicationRecord
  belongs_to :character

  validates :kind, inclusion: { in: Catalog.piece_keys }, uniqueness: { scope: :character_id }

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

  def toggle_prop!(key, on: nil)
    raise ArgumentError, "#{key.inspect} is not a prop of #{kind}" unless Catalog.prop_keys_for(kind).include?(key)

    toggle_in_list!(:props, key, on:)
  end

  def props_count
    (props & Catalog.prop_keys_for(kind)).size
  end

  # How many props the piece holds: what its count is out of.
  def props_total
    Catalog.slots_for(kind)
  end

  def props?
    props_total.positive?
  end

  def complete?
    props? && props_count >= props_total
  end
end
