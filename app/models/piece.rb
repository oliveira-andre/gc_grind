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

  def toggle_owned!
    with_lock do
      update!(owned: !owned)
      owned
    end
  end

  def toggle_prop!(key)
    raise ArgumentError, "#{key.inspect} is not a prop of #{kind}" unless Catalog.prop_keys_for(kind).include?(key)

    # The lock re-reads the row, so a tick made from a stale copy does not overwrite another one.
    with_lock do
      added = !prop?(key)
      update!(props: added ? props + [ key ] : props - [ key ])
      added
    end
  end

  def props_count
    (props & Catalog.prop_keys_for(kind)).size
  end

  def props_total
    applicable_props.size
  end

  def complete?
    props_count == props_total
  end
end
