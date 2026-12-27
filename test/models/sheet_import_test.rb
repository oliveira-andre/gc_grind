require "test_helper"
require "support/player_sheet"

# What the player's spreadsheet says, read into the app's own terms.
class SheetImportTest < ActiveSupport::TestCase
  include PlayerSheet

  ALL_GEAR = (Catalog.piece_keys - %w[ tornozeleira ]).freeze

  def read(*characters, **options) = SheetImport.read(player_sheet(*characters, **options))
  def said_of(name, *characters) = read(*characters).characters.fetch(name)

  test "a character as the sheet has it: power, grade, gear, titles, missões and props" do
    reading = read({ name: "UNO", power: ">2000K", grade: "CAOS", anel: "CICLO 4", tornozeleira: "APOCALIPSE 5", renak: "OK",
                     missoes: "OK", frag_infinito: 236,
                     props: { "Elmo" => "TTTTT", "Cota" => "TTFTT", "Anel" => "TTTT-", "Brinco" => "TFTF-" } })
    uno = reading.characters.fetch("UNO")

    assert_equal [ "UNO" ], reading.characters.keys
    assert_equal [], reading.problems
    assert_equal [ 2000, "caos", 236, true ], uno.values_at("power_k", "tier", "frag_infinito", "cristais_missoes")
    assert_equal Catalog.piece_keys.index_with { true }, uno["owned"]
    assert_equal({ "renak" => true, "vazio_1" => true }, uno["titles"])
    assert_equal %w[ acerto_critico dano_critico ataque ataque_especial back_attack ], reading.prop_columns
    assert_equal Catalog.pieces_with_props.map(&:key).sort, uno["props"].keys.sort
    assert_equal [ %w[ acerto_critico dano_critico ataque ataque_especial back_attack ],
                   %w[ acerto_critico dano_critico ataque_especial back_attack ],
                   %w[ acerto_critico dano_critico ataque ataque_especial ], %w[ acerto_critico ataque ], [] ],
      uno["props"].values_at("elmo", "cota", "anel", "brinco", "piercing")
  end

  test "X and FALTA mean no; OK, a name or a number means the character has the piece" do
    arme = said_of("ARME", { name: "ARME", tornozeleira: "X", mascara: "FALTA", asas: "X", capa: "FALTA", elmo: 300, colar: "ok" })
    assert_equal ALL_GEAR - %w[ mascara asas capa ], arme["owned"].select { |_, had| had }.keys.sort_by { |key| Catalog.piece_keys.index(key) }
    assert_equal %w[ asas capa mascara tornozeleira ], arme["owned"].reject { |_, had| had }.keys.sort
  end

  test "the BRINCO/PIERCING grade is kept as it is, and says whether the character has the two pieces" do
    grades = { "CAOS" => [ "caos", true ], "DIMENSIONAL" => [ "dimensional", true ], "ÉPICOS" => [ "epicos", true ],
               "épicos" => [ "epicos", true ], "EM PROGRESSO" => [ "em_progresso", false ], "FALTA" => [ "falta", false ] }
    reading = read(*grades.keys.each_with_index.map { |grade, index| { name: "C#{index}", grade: } })
    assert_equal [], reading.problems
    assert_equal grades.values, reading.characters.values.map { |said| [ said["tier"], said["owned"]["brinco"] ] }
    assert_equal grades.values.map(&:last), reading.characters.values.map { |said| said["owned"]["piercing"] }
  end

  test "the DESMACHE block says nothing about having Brinco and Piercing" do
    assert_equal [ true, true ], said_of("UNO", { name: "UNO", grade: "CAOS" })["owned"].values_at("brinco", "piercing")
  end

  test "the block below: frag infinito is a number, the titles and missões are OK or not" do
    reading = read({ name: "A", frag_infinito: 236.0, renak: "OK", vazio_1: "OK", missoes: "OK" },
                   { name: "B", frag_infinito: 0, renak: "FALTA", vazio_1: "X", missoes: "FALTA." },
                   { name: "C", frag_infinito: nil, renak: "X", vazio_1: "ok", missoes: "X" })
    assert_equal [], reading.problems
    assert_equal [ [ 236, { "renak" => true, "vazio_1" => true }, true ], [ 0, { "renak" => false, "vazio_1" => false }, false ],
                   [ nil, { "renak" => false, "vazio_1" => true }, false ] ],
      reading.characters.values.map { |said| [ said["frag_infinito"], said["titles"], said["cristais_missoes"] ] }
    assert_not reading.characters["C"].key?("frag_infinito"), "an empty cell says nothing"
  end

  test "an empty cell says nothing about that thing" do
    uno = said_of("UNO", { name: "UNO", power: nil, grade: nil, anel: nil, elmo: nil, renak: nil, missoes: nil })
    assert_not uno.key?("power_k")
    assert_not uno.key?("tier")
    assert_not uno.key?("cristais_missoes")
    assert_equal({ "vazio_1" => true }, uno["titles"])
    assert_equal ALL_GEAR - %w[ anel elmo brinco piercing ], uno["owned"].select { |_, had| had }.keys.sort_by { |key| Catalog.piece_keys.index(key) }
    assert_equal %w[ tornozeleira ], uno["owned"].reject { |_, had| had }.keys
  end

  test "power is read with or without the sign and the K" do
    powers = { ">2000K" => 2000, "> 1750 k" => 1750, "1450K" => 1450, 1300 => 1300, "0K" => 0 }
    reading = read(*powers.keys.each_with_index.map { |power, index| { name: "C#{index}", power: } })
    assert_equal [], reading.problems
    assert_equal powers.values, reading.characters.values.map { |said| said["power_k"] }
  end

  test "the dungeon columns are not read" do
    uno = said_of("UNO", { name: "UNO", dungeons: "OK" })
    assert_equal %w[ cristais_missoes owned power_k props tier titles ], uno.keys.sort
  end

  test "props: TRUE is had, FALSE is not, N/A is a prop the piece does not have" do
    reading = read({ name: "UNO", props: { "Elmo" => "TFTFT", "Escudos" => "FFFFT", "Anel" => "FTFT-", "Piercing" => "TTTT-" } },
                   { name: "EREB", props: { "Máscara" => "TTTTF" } })
    assert_equal [], reading.problems
    uno, ereb = reading.characters.values_at("UNO", "EREB")
    assert_equal [ %w[ acerto_critico ataque back_attack ], %w[ back_attack ], %w[ dano_critico ataque_especial ],
                   %w[ acerto_critico dano_critico ataque ataque_especial ], [] ],
      uno["props"].values_at("elmo", "escudo", "anel", "piercing", "cota")
    assert_equal [ %w[ acerto_critico dano_critico ataque ataque_especial ], [] ], ereb["props"].values_at("mascara", "elmo")
  end

  test "names lose their spaces and capitals, and the wiki's other names are the same characters" do
    reading = read({ name: "decane " }, { name: " Lime" }, { name: "RUFUS" }, { name: "Ley" })
    assert_equal %w[ DECANE HOLY LUPUS REY ], reading.characters.keys
    assert_equal [], reading.problems
  end

  test "what cannot be read is named with its tab and cell, and left out" do
    reading = read({ name: "UNO", power: "a lot", grade: "MÍTICO", renak: "TALVEZ", missoes: "sim?", frag_infinito: "many",
                     props: { "Elmo" => "TTTTT" } })
    uno = reading.characters.fetch("UNO")
    assert_equal [ "AT+Farm GeralMissões, A2: “a lot” is not a power, like >1300K",
                   "AT+Farm GeralMissões, K2: “MÍTICO” is not one of Falta, Em progresso, Épicos, Dimensional and Caos",
                   "AT+Farm GeralMissões, J6: “many” is not a number",
                   "AT+Farm GeralMissões, O6: “TALVEZ” is neither OK nor FALTA or X",
                   "AT+Farm GeralMissões, R6: “sim?” is neither OK nor FALTA or X" ], reading.problems
    assert_equal %w[ owned props titles ], uno.keys.sort
    assert_equal({ "vazio_1" => true }, uno["titles"])
    assert_equal ALL_GEAR - %w[ brinco piercing ], uno["owned"].select { |_, had| had }.keys.sort_by { |key| Catalog.piece_keys.index(key) }
  end

  # The file comes from whoever can reach the app: what it can make the reading say and keep is bounded.
  test "text far longer than anything the sheet says is quoted short, and is no word the reader knows" do
    long = "FALTA #{"x" * 500}"
    reading = read({ name: "UNO", grade: long, renak: long, mascara: long })
    assert_equal [ "AT+Farm GeralMissões, K2: “FALTA #{"x" * 31}...” is not one of Falta, Em progresso, Épicos, Dimensional and Caos",
                   "AT+Farm GeralMissões, O6: “FALTA #{"x" * 31}...” is neither OK nor FALTA or X" ], reading.problems
    assert_equal true, reading.characters["UNO"]["owned"]["mascara"]
    assert reading.problems.all? { |line| line.size < 200 }
  end

  test "past a number of cells that cannot be read, the rest are counted and not listed" do
    reading = stub_const(SheetImport, :PROBLEMS_LIMIT, 3) do
      read(*(1..5).map { |index| { name: "C#{index}", power: "a lot", grade: "MÍTICO" } })
    end
    assert_equal [ "AT+Farm GeralMissões, A2: “a lot” is not a power, like >1300K",
                   "AT+Farm GeralMissões, K2: “MÍTICO” is not one of Falta, Em progresso, Épicos, Dimensional and Caos",
                   "AT+Farm GeralMissões, A3: “a lot” is not a power, like >1300K",
                   "And 7 more cells that could not be read." ], reading.problems
  end

  test "past a number of characters no sheet of the game has, the rest are not read" do
    reading = stub_const(SheetImport, :CHARACTERS_LIMIT, 2) do
      read({ name: "A", power: ">1K" }, { name: "B", power: ">2K" }, { name: "C", power: ">3K" }, { name: "D" })
    end
    assert_equal %w[ A B ], reading.characters.keys
    assert_equal [ 1, 2 ], reading.characters.values.map { |said| said["power_k"] }
    assert_equal [ "The sheet has more than 2 characters: the ones after B are not read" ], reading.problems
  end

  test "a tab with a very long name is named short" do
    reading = read({ name: "UNO", power: "a lot" }, main_tab: "T#{"a" * 300}")
    assert_equal [ "T#{"a" * 36}..., A2: “a lot” is not a power, like >1300K" ], reading.problems
  end

  test "props that cannot be read are named and that piece is left out" do
    workbook = player_sheet({ name: "UNO", props: { "Elmo" => "TTTTT" } })
    sheets = Xlsx.read(workbook)
    cells = { "B5" => "Cinto", "C6" => "talvez", "G17" => true }
    path = xlsx_file({ sheets[0].name => to_cells(sheets[0]), sheets[1].name => to_cells(sheets[1]).merge(cells) })

    reading = SheetImport.read(path)
    assert_equal [ "Props Itens, B5: “Cinto” is not a piece that has props",
                   "Props Itens, C6: “talvez” is neither TRUE nor FALSE",
                   "Props Itens, G17: Anel has no Back Attack" ], reading.problems
    assert_equal Catalog.pieces_with_props.map(&:key) - %w[ elmo cota anel ], reading.characters["UNO"]["props"].keys
  end

  test "a character written twice is read once, and the second time is named" do
    reading = read({ name: "UNO", power: ">2000K" }, { name: "uno ", power: ">1K" })
    assert_equal 2000, reading.characters.fetch("UNO")["power_k"]
    assert_includes reading.problems, "AT+Farm GeralMissões, C3: UNO is in the sheet twice; the first row is the one read"
  end

  test "the tabs are found by their headings, whatever they are called, wherever they are and whatever is hidden" do
    path = player_sheet({ name: "UNO", power: ">2000K", props: { "Elmo" => "TTTTT" } }, main_tab: "Geral", props_tab: "P",
                        more_tabs: { "Old" => main_rows([ PlayerSheet::DEFAULTS.merge(name: "UNO", power: ">1K") ]) }, hidden: [ "Old" ])
    sheets = Xlsx.read(path)
    old, main, props = sheets.values_at(2, 0, 1)
    shuffled = xlsx_file({ "Notes" => { "A1" => "nothing here" }, old.name => to_cells(old), props.name => to_cells(props),
                           main.name => to_cells(main) }, hidden: [ old.name ])

    [ path, shuffled ].each do |file|
      uno = SheetImport.read(file).characters.fetch("UNO")
      assert_equal [ 2000, 5 ], [ uno["power_k"], uno["props"]["elmo"].size ]
    end
  end

  test "the columns are found by their headings, not by their letters" do
    workbook = Xlsx.read(player_sheet({ name: "UNO", power: ">2000K", grade: "CAOS", mascara: "FALTA", renak: "OK" }))
    moved = to_cells(workbook[0]).transform_keys { |ref| ref.sub(/\A[A-Z]+/) { |letters| column_letters(column_number(letters) + 3) } }
    moved = moved.transform_keys { |ref| ref.sub(/\d+\z/) { |row| (row.to_i + 2).to_s } }
    uno = SheetImport.read(xlsx_file({ "Geral" => moved, "Props Itens" => to_cells(workbook[1]) })).characters.fetch("UNO")
    assert_equal [ 2000, "caos", false, true ], [ uno["power_k"], uno["tier"], uno["owned"]["mascara"], uno["titles"]["renak"] ]
  end

  test "without a props tab the rest is read, and it says so" do
    reading = read({ name: "UNO", power: ">2000K" }, props_tab: nil)
    assert_equal [ 2000, false ], [ reading.characters["UNO"]["power_k"], reading.characters["UNO"].key?("props") ]
    assert_equal [], reading.prop_columns
    assert_equal [ "No tab with the headings Personagem and Peça: props are left as they are" ], reading.problems
  end

  test "a workbook that is not the player's sheet is refused" do
    [ xlsx_file({ "Budget" => [ [ "Month", "Spent" ], [ "Jan", 10 ] ] }),
      player_sheet({ name: "UNO" }, hidden: [ "AT+Farm GeralMissões" ]) ].each do |path|
      error = assert_raises(SheetImport::NotTheSheet) { SheetImport.read(path) }
      assert_equal "No tab of this file has the sheet's headings (CHAR, BRINCO/PIERCING, ELMO and the others).", error.message
    end
    assert_raises(Xlsx::Unreadable) { SheetImport.read(zip_file("readme.txt" => "hello")) }
  end

  private
    # A tab read back into the cells the writer takes, text as text.
    def to_cells(sheet)
      sheet.row_numbers.flat_map { |row| sheet.row(row).map { |column, text| [ "#{column}#{row}", text ] } }.to_h
    end

    def column_number(letters) = letters.each_char.reduce(0) { |number, letter| number * 26 + letter.ord - 64 }
end
