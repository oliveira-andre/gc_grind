require "test_helper"

class SeedsTest < ActiveSupport::TestCase
  # The order of the wiki's character list, which is the order they came to the game in. Ereb, the newest, is last.
  NAMES = %w[ ELESIS LIRE ARME LASS RYAN RONAN AMY JIN SIEGHART MARI DIO ZERO REY LUPUS LIN AZIN HOLY EDEL VEIGAS
              UNO DECANE AI KALLIA IRIS EREB ].freeze

  setup { Rails.application.load_seed }

  def find(name) = Profile.named("b1gb0ss").characters.includes(:pieces).find_by!(name: name)

  test "imports the 25 characters in the wiki's order, each with 17 pieces" do
    assert_equal NAMES, Character.ordered.pluck(:name)
    assert_equal 425, Piece.count
    assert_equal (1..25).to_a, Character.ordered.pluck(:position)
  end

  test "the file lists the characters of the game, in the game's order" do
    assert_equal Catalog.character_names, NAMES
  end

  test "the sheet's characters go to the player's own profile, made when it is missing" do
    assert_equal %w[ b1gb0ss ], Profile.pluck(:username)
    assert_equal 25, Profile.named("b1gb0ss").characters.count
  end

  test "seeding never reaches another profile" do
    friend = Profile.start("friend")
    find("EDEL").destroy
    Rails.application.load_seed
    assert_equal [ 25, 25 ], [ Profile.named("b1gb0ss").characters.count, friend.characters.count ]
    assert_equal [ [ 0, [] ] ], friend.characters.pluck(:power_k, :dungeons_done).uniq
    assert_equal 0, friend.pieces.where(owned: true).count
  end

  test "power" do
    assert_equal [ 750, 1200, 1250, 150, 450 ], %w[ EREB UNO MARI KALLIA EDEL ].map { |name| find(name).power_k }
  end

  test "dungeons" do
    assert_equal %w[ calnat ilusoes void_123 void_4 ], find("EREB").dungeons_done.sort
    assert_equal %w[ calnat void_123 ], find("MARI").dungeons_done.sort
    assert_equal %w[ calnat ], find("HOLY").dungeons_done
    assert_equal [], find("IRIS").dungeons_done
  end

  test "account totals match the sheet" do
    summary = AccountSummary.new(Character.ordered.includes(:pieces))
    assert_equal [ 44, 50 ], [ summary.daily_left, summary.daily_total ]
    assert_equal [ 90, 100 ], [ summary.weekly_left, summary.weekly_total ]
    assert_equal [ 242, 1800 ], [ summary.props_count, summary.props_total ]
    assert_equal [ 29, 375 ], [ summary.complete_pieces, summary.pieces_total ]
  end

  test "props are imported for six characters only" do
    assert_equal [ 45, 66, 39, 31, 28, 33 ],
      %w[ UNO EREB IRIS KALLIA MARI VEIGAS ].map { |name| find(name).props_count }
    assert_equal [ 0, 0, 0 ], %w[ AI DIO SIEGHART ].map { |name| find(name).props_count }
  end

  test "gear" do
    assert_equal 13, find("EREB").gear_count
    assert_equal %w[ Máscara Asas Colar Tornozeleira ], find("EREB").missing_pieces.map(&:label)
    assert_equal [ 15, 3, 2 ], %w[ UNO SIEGHART RYAN ].map { |name| find(name).gear_count }
  end

  test "kept trackers" do
    assert_equal %w[ caos caos falta falta ], %w[ EREB MARI HOLY IRIS ].map { |name| find(name).tier }
    assert_equal [ true, true, false ], %w[ EREB HOLY IRIS ].map { |name| find(name).infinito_3 }
    assert_equal %w[ renak vazio_1 ], find("UNO").titles.sort
    assert_equal %w[ vazio_1 ], find("EREB").titles
    assert Character.all.all?(&:cristais_missoes)
    assert Character.all.all? { |character| character.frag_infinito.nil? }
  end

  test "seeding again changes nothing and never overwrites progress" do
    ereb = find("EREB")
    ereb.update!(power_k: 999)
    ereb.toggle_dungeon!("tod")
    ereb.pieces.find_by!(kind: "mascara").toggle_owned!

    Rails.application.load_seed

    assert_equal [ 25, 425 ], [ Character.count, Piece.count ]
    ereb = find("EREB")
    assert_equal 999, ereb.power_k
    assert ereb.dungeon_done?("tod")
    assert ereb.pieces.find_by!(kind: "mascara").owned
  end

  test "a character missing from the database is added at the end without touching the others" do
    find("EDEL").destroy
    find("EREB").update!(power_k: 999)
    Rails.application.load_seed
    assert_equal 999, find("EREB").power_k
    assert_equal NAMES - %w[ EDEL ] + %w[ EDEL ], Character.ordered.pluck(:name)
  end

  test "seeding again leaves an order the player chose as it is" do
    find("EREB").insert_at(1)
    Rails.application.load_seed
    assert_equal %w[ EREB ] + (NAMES - %w[ EREB ]), Character.ordered.pluck(:name)
  end

  test "a key that is not in the lists stops the seeding, naming the character and the key" do
    { "piece" => [ "elmoo", { "owned" => %w[ elmoo ] } ],
      "piece with props" => [ "cotta", { "props" => { "cotta" => %w[ ataque ] } } ],
      "prop" => [ "atake", { "props" => { "elmo" => %w[ atake ] } } ],
      "prop that piece cannot have" => [ "back_attack", { "props" => { "anel" => %w[ back_attack ] } } ],
      "dungeon" => [ "tood", { "dungeons_done" => %w[ tood ] } ],
      "title" => [ "renac", { "titles" => %w[ renac ] } ],
      "tier" => [ "caoss", { "tier" => "caoss" } ] }.each do |what, (key, attributes)|
      error = assert_raises(RuntimeError, what) { seed_from([ { "name" => "NEWBIE", "owned" => [] }.merge(attributes) ]) }
      assert_includes error.message, "NEWBIE", what
      assert_includes error.message, key, what
      assert_not Character.exists?(name: "NEWBIE"), what
    end
  end

  test "a piece listed with more props than it holds stops the seeding, naming the character and the piece" do
    entry = { "name" => "NEWBIE", "owned" => [], "props" => { "elmo" => Catalog.prop_keys_for("elmo"),
                                                              "cota" => %w[ ataque mp ] } }
    error = assert_raises(RuntimeError) { seed_from([ entry ]) }
    assert_equal "NEWBIE was not created. More props than the piece holds: elmo", error.message
    assert_not Character.exists?(name: "NEWBIE")
  end

  test "mp is imported like any prop" do
    seed_from([ { "name" => "NEWBIE", "owned" => %w[ anel ], "props" => { "anel" => %w[ ataque mp ] } } ])
    assert_equal %w[ ataque mp ], find("NEWBIE").pieces.find_by!(kind: "anel").props
  end

  test "a new character goes to the end of the board, wherever it is in the file" do
    seed_from([ { "name" => "NEWBIE", "owned" => [] } ])
    assert_equal NAMES + %w[ NEWBIE ], Character.ordered.pluck(:name)
  end

  private
    # Seeds from these entries instead of the real file.
    def seed_from(entries)
      Tempfile.create([ "characters", ".yml" ]) do |file|
        file.write(entries.to_yaml)
        file.flush
        ENV["CHARACTERS_FILE"] = file.path
        Rails.application.load_seed
      end
    ensure
      ENV.delete("CHARACTERS_FILE")
    end
end
