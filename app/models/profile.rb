# Whose progress it is. A profile is opened with its username alone: there are no passwords.
class Profile < ApplicationRecord
  USERNAME_FORMAT = /\A[a-z0-9._-]+\z/
  USERNAME_MESSAGE = "can only have letters, numbers, dots, dashes and underscores"

  has_many :characters, dependent: :destroy
  has_many :pieces, through: :characters

  # Stored in lower case, and looked up that way too: "B1gB0ss" finds b1gb0ss.
  normalizes :username, with: ->(username) { username.strip.downcase }

  validates :username, presence: true, uniqueness: true, length: { maximum: 30 }
  validates :username, format: { with: USERNAME_FORMAT, message: USERNAME_MESSAGE }, if: -> { username.present? }

  def self.named(username)
    find_by(username: username.to_s)
  end

  # A new profile with every character of the game and nothing done yet. Either all of it is saved or none; the
  # profile that comes back says which, and why not.
  def self.start(username)
    new(username:).tap do |profile|
      transaction { profile.add_missing_characters! if profile.save }
    end
  end

  # The game's characters go to the end of the board in the game's order. Those the profile already has stay as they
  # are, so this is also how a character that joins the game later reaches a profile.
  # Puts the board back in the game's order, the one a new profile starts with. A character the lists do not name goes
  # after the others, in the order it had. Only the places change, and in one statement, so every card moves or none
  # does. Says how many characters the board has.
  def restore_initial_order!
    characters.update_all([ <<~SQL.squish, Catalog.character_names, id ])
      position = (
        SELECT place FROM (
          SELECT id, ROW_NUMBER() OVER (
            ORDER BY array_position(ARRAY[?]::varchar[], name) NULLS LAST, position, id
          ) AS place
          FROM characters WHERE profile_id = ?
        ) AS ranked
        WHERE ranked.id = characters.id
      )
    SQL
  end

  def add_missing_characters!
    (Catalog.character_names - characters.pluck(:name)).each { |name| characters.create!(name:) }
  end
end
