require "test_helper"

class ProfileTest < ActiveSupport::TestCase
  test "a username is stored in lower case, without the spaces around it" do
    assert_equal "b1gb0ss", Profile.create!(username: "  B1gB0ss ").reload.username
  end

  test "two profiles cannot have the same username, whatever the capitals" do
    Profile.create!(username: "mari")
    again = Profile.new(username: "MARI")
    assert_not again.valid?
    assert_equal [ "Username has already been taken" ], again.errors.full_messages
  end

  test "a username is letters, numbers, dots, dashes and underscores, at most 30 of them" do
    [ "a", "b1gb0ss", "the.boss", "big-boss", "big_boss", "a" * 30 ].each do |username|
      assert Profile.new(username:).valid?, username
    end
    [ "", " ", nil, "big boss", "boss!", "a/b", "ação", "a" * 31 ].each do |username|
      assert_not Profile.new(username:).valid?, username.inspect
    end
  end

  test "the database itself refuses a username with a capital, and one that is taken" do
    insert = ->(username) do
      Profile.transaction(requires_new: true) do
        Profile.connection.execute("INSERT INTO profiles (username, created_at, updated_at) VALUES ('#{username}', now(), now())")
      end
    end

    assert_raises(ActiveRecord::StatementInvalid) { insert.call("Shouty") }
    insert.call("quiet")
    assert_raises(ActiveRecord::RecordNotUnique) { insert.call("quiet") }
    assert_equal %w[ quiet ], Profile.pluck(:username)
  end

  test "named finds a profile however its name is typed, and nothing for a name nobody has" do
    profile = Profile.create!(username: "b1gb0ss")
    assert_equal profile, Profile.named(" B1GB0SS ")
    [ "nobody", "", "   ", nil ].each { |username| assert_nil Profile.named(username), username.inspect }
  end

  test "a profile that is started has every character of the game, in the game's order, with nothing done" do
    profile = Profile.start(" Newbie ")
    assert profile.persisted?
    assert_equal "newbie", profile.username
    assert_equal [ Catalog.character_names, (1..25).to_a ],
      [ profile.characters.ordered.pluck(:name), profile.characters.ordered.pluck(:position) ]
    assert_equal [ [ 0, [], "falta" ] ], profile.characters.pluck(:power_k, :dungeons_done, :tier).uniq
    assert_equal [ 375, 0 ], [ profile.pieces.count, profile.pieces.where(owned: true).count ]
  end

  test "a profile that cannot be started leaves nothing behind and says why" do
    Profile.create!(username: "taken")
    profile = Profile.start("Taken")
    assert_not profile.persisted?
    assert_equal [ "Username has already been taken" ], profile.errors.full_messages
    assert_equal [ 1, 0 ], [ Profile.count, Character.count ]
  end

  test "two profiles keep their own progress for characters of the same name" do
    mine, yours = Profile.start("mine"), Profile.start("yours")
    mine.characters.find_by!(name: "ELESIS").update!(power_k: 500)
    assert_equal 0, yours.characters.find_by!(name: "ELESIS").power_k
  end

  test "add_missing_characters! gives a profile the characters it lacks and leaves the ones it has alone" do
    lire = create_character(name: "LIRE", position: 1, power_k: 500)
    profile.add_missing_characters!
    assert_equal [ 25, 500, 1 ], [ profile.characters.count, lire.reload.power_k, lire.position ]
    assert_equal %w[ LIRE ] + (Catalog.character_names - %w[ LIRE ]), profile.characters.ordered.pluck(:name)
  end
end
