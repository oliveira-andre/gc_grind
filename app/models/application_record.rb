class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  private
    # Adds or removes key as on says, or flips it when on is nil. Says whether the list now has it.
    # The lock re-reads the row, so a tick made from a stale copy does not overwrite another one.
    def toggle_in_list!(attribute, key, on:)
      with_lock do
        list = self[attribute]
        on = !list.include?(key) if on.nil?
        update!(attribute => on ? list | [ key ] : list - [ key ])
        on
      end
    end
end
