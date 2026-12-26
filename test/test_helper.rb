ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
abort "Tests must run in the test environment (got #{Rails.env}). Refusing to touch this database." unless Rails.env.test?

# DATABASE_URL can point the test environment at any database. This has to come before rails/test_help, which may
# already rebuild the schema of the one it finds.
database = ActiveRecord::Base.connection_db_config.database
unless database.to_s.start_with?("gc_grind_test")
  abort "Tests must run against a database named gc_grind_test* (got #{database.inspect}). Refusing to touch it."
end

require "rails/test_help"

# The CI seed check (`db:seed:replant` in test) and `db:prepare` inside the dev container leave the 25 seeded
# characters in the test database. Every run starts from an empty one. Safe: the guards above already ran.
Piece.delete_all
Character.delete_all
Profile.delete_all

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # The profile a test's characters belong to, and the one its requests are made as, unless it says otherwise.
    def profile
      @profile ||= Profile.create!(username: "tester")
    end

    def create_character(name: "EREB", position: 1, profile: self.profile, **attributes)
      Character.create!(profile:, name:, position:, **attributes)
    end

    def own(character, kinds)
      character.pieces.where(kind: kinds).update_all(owned: true)
      character.pieces.reset
    end

    def set_props(character, kind, props)
      character.pieces.find_by!(kind:).update!(props:)
      character.pieces.reset
    end
  end
end

module ActionDispatch
  class IntegrationTest
    # Every request is made as the test's profile, unless the test logs out or logs in as another.
    setup { log_in }

    def log_in(as = profile)
      post session_path, params: { username: as.username }
    end

    def log_out
      delete session_path
    end
  end
end
