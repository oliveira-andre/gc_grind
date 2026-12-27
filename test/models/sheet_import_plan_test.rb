require "test_helper"

# What importing a sheet would change on a profile's board, and doing it.
class SheetImportPlanTest < ActiveSupport::TestCase
  FIVE = %w[ acerto_critico dano_critico ataque ataque_especial back_attack ].freeze

  setup do
    @uno = create_character(name: "UNO", position: 1, power_k: 1200, tier: "caos", titles: %w[ renak vazio_1 ],
                            cristais_missoes: true, frag_infinito: 5, infinito_3: true, dungeons_done: %w[ tod void_4 ])
    @arme = create_character(name: "ARME", position: 2, power_k: 550)
    own(@uno, %w[ elmo cota tornozeleira ])
    set_props(@uno, "elmo", %w[ ataque back_attack ])
    set_props(@uno, "anel", %w[ ataque ])
  end

  def plan(characters, prop_columns: FIVE) = SheetImport::Plan.new(profile, characters:, prop_columns:)

  def state(character = @uno)
    character.reload
    [ character.attributes.except("updated_at"), character.pieces.order(:kind).pluck(:kind, :owned, :props) ]
  end

  test "a sheet that says what the board already has changes nothing" do
    same = plan({ "UNO" => { "power_k" => 1200, "tier" => "caos", "frag_infinito" => 5, "cristais_missoes" => true,
                             "titles" => { "renak" => true, "vazio_1" => true, "harkyon" => false },
                             "owned" => { "elmo" => true, "cota" => true, "capa" => false },
                             "props" => { "elmo" => %w[ back_attack ataque ], "cota" => [] } } })
    before = [ state, @uno.updated_at, @uno.pieces.order(:kind).pluck(:updated_at) ]

    assert_equal [], same.entries
    assert_equal 0, same.apply!
    assert_equal before, [ state, @uno.reload.updated_at, @uno.pieces.order(:kind).pluck(:updated_at) ]
  end

  test "the lines say what would change, thing by thing" do
    entries = plan({ "UNO" => { "power_k" => 2000, "tier" => "dimensional", "frag_infinito" => 236, "cristais_missoes" => false,
                                "titles" => { "renak" => false, "harkyon" => true },
                                "owned" => { "elmo" => true, "cota" => false, "capa" => true, "bota" => true, "tornozeleira" => false },
                                "props" => { "elmo" => FIVE, "anel" => [], "bota" => %w[ ataque ] } },
                     "ARME" => { "power_k" => 1350 } }).entries

    assert_equal [ @uno, @arme ], entries.map(&:character)
    assert_equal [ "Power: 1200K → 2000K", "Brinco/Piercing: Caos → Dimensional", "Frag Infinito: 5 → 236", "Missões: yes → no",
                   "Títulos: + Harkyon, − Renak", "Gear: 3 → 3 of 17 (+ Bota, Capa; − Cota, Tornozeleira)",
                   "Props: 3 → 6 of 72" ], entries.first.lines
    assert_equal [ "Elmo: + Acerto Crítico, Dano Crítico, Ataque Especial", "Bota: + Ataque", "Anel: − Ataque" ], entries.first.prop_lines
    assert_equal [ [ "Power: 550K → 1350K" ], [] ], [ entries.last.lines, entries.last.prop_lines ]
  end

  test "a number that was empty, and the other way round" do
    assert_equal [ "Frag Infinito: none → 0" ], plan({ "ARME" => { "frag_infinito" => 0 } }).entries.first.lines
  end

  test "apply! makes the board what the sheet says and says how many characters changed" do
    made = plan({ "UNO" => { "power_k" => 2000, "tier" => "dimensional", "frag_infinito" => 236, "cristais_missoes" => false,
                             "titles" => { "renak" => false, "harkyon" => true },
                             "owned" => { "cota" => false, "capa" => true, "tornozeleira" => false },
                             "props" => { "elmo" => FIVE, "anel" => [], "bota" => %w[ ataque ] } },
                  "ARME" => { "power_k" => 550 } }).apply!

    assert_equal 1, made
    @uno.reload
    assert_equal [ 2000, "dimensional", 236, false, %w[ harkyon vazio_1 ] ],
      [ @uno.power_k, @uno.tier, @uno.frag_infinito, @uno.cristais_missoes, @uno.titles.sort ]
    assert_equal %w[ Elmo Capa ], @uno.ordered_pieces.select(&:owned?).map(&:label)
    assert_equal [ FIVE, [], %w[ ataque ] ], %w[ elmo anel bota ].map { |kind| @uno.pieces.find_by!(kind:).props }
    assert_equal [], plan({ "UNO" => { "power_k" => 2000, "props" => { "elmo" => FIVE } } }).entries, "a second import has nothing left to do"
  end

  test "what the sheet does not speak of stays as it is" do
    before = state
    plan({ "UNO" => { "power_k" => 2000 } }).apply!
    after = state
    assert_equal 2000, after.first["power_k"]
    assert_equal [ before.first.except("power_k"), before.last ], [ after.first.except("power_k"), after.last ]
    assert_equal [ %w[ tod void_4 ], true ], [ @uno.dungeons_done, @uno.infinito_3 ]
  end

  test "a prop the sheet has no column for is kept while the piece has room, and gives way when it has none" do
    set_props(@uno, "elmo", %w[ ataque mp ])
    set_props(@uno, "cota", %w[ mp ])
    set_props(@uno, "anel", %w[ mp ataque ])
    entry = plan({ "UNO" => { "props" => { "elmo" => FIVE, "cota" => %w[ ataque ], "anel" => %w[ acerto_critico dano_critico ataque ] } } })
    assert_equal [ "Elmo: + Acerto Crítico, Dano Crítico, Ataque Especial, Back Attack; − MP", "Cota: + Ataque",
                   "Anel: + Acerto Crítico, Dano Crítico" ], entry.entries.first.prop_lines
    entry.apply!
    assert_equal [ FIVE, %w[ ataque mp ], %w[ acerto_critico dano_critico ataque mp ] ],
      %w[ elmo cota anel ].map { |kind| @uno.pieces.find_by!(kind:).props }
  end

  test "a prop the sheet does have a column for is unticked when the sheet does not tick it" do
    set_props(@uno, "elmo", %w[ ataque mp ])
    plan({ "UNO" => { "props" => { "elmo" => %w[ dano_critico ] } } }, prop_columns: FIVE + %w[ mp ]).apply!
    assert_equal %w[ dano_critico ], @uno.pieces.find_by!(kind: "elmo").props
  end

  test "names the sheet has and the board lacks, and the other way round, are told apart and nothing is made" do
    theirs = plan({ "UNO" => { "power_k" => 1 }, "NEWBIE" => { "power_k" => 5 }, "OTHER" => {} })
    assert_equal [ %w[ NEWBIE OTHER ], %w[ ARME ] ], [ theirs.strangers, theirs.absent ]
    assert_no_difference -> { Character.count } do
      assert_equal 1, theirs.apply!
    end
    assert_equal [ 1, 550 ], [ @uno.reload.power_k, @arme.reload.power_k ]
  end

  test "another profile's character of the same name is not touched" do
    other = create_character(name: "UNO", position: 1, power_k: 7, profile: Profile.create!(username: "other"))
    plan({ "UNO" => { "power_k" => 2000, "owned" => { "capa" => true } } }).apply!
    assert_equal [ 7, 0 ], [ other.reload.power_k, other.pieces.where(owned: true).count ]
  end

  test "apply! is all or nothing" do
    before = [ state(@uno), state(@arme) ]
    broken = plan({ "UNO" => { "power_k" => 2000, "owned" => { "capa" => true }, "props" => { "bota" => %w[ ataque ] } },
                    "ARME" => { "power_k" => 1350, "tier" => "mitico" } })
    assert_raises(ActiveRecord::RecordInvalid) { broken.apply! }
    assert_equal before, [ state(@uno), state(@arme) ]
  end

  test "what is not in the lists is passed over, not stored" do
    odd = plan({ "UNO" => { "owned" => { "cinto" => true }, "props" => { "cinto" => %w[ ataque ], "elmo" => %w[ lifesteal ataque back_attack ] },
                            "titles" => { "campeao" => true }, "password" => "x", "position" => 9 } })
    assert_equal [], odd.entries
    assert_equal 0, odd.apply!
  end
end
