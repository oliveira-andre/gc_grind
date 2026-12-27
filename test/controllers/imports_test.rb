require "test_helper"
require "support/player_sheet"

# Importing the spreadsheet: choose the file, see what would change, then change it.
class ImportsTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier
  include PlayerSheet

  EXCEL = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet".freeze

  setup do
    @uno = create_character(name: "UNO", position: 1, power_k: 1200, tier: "caos", titles: %w[ vazio_1 ], dungeons_done: %w[ tod ])
    @arme = create_character(name: "ARME", position: 2, power_k: 550)
    own(@uno, Catalog.piece_keys - %w[ tornozeleira ])
  end

  def upload(path) = Rack::Test::UploadedFile.new(path, EXCEL)

  def sheet(*characters, **options)
    upload(player_sheet({ name: "UNO", power: ">2000K", grade: "CAOS", renak: "OK", props: { "Elmo" => "TTTTT" } },
                        { name: "ARME", power: ">1350K", grade: "EM PROGRESSO" }, *characters, **options))
  end

  def stored
    [ @uno, @arme ].map { |character| [ character.reload.attributes, character.pieces.order(:kind).pluck(:kind, :owned, :props) ] }
  end

  # The reading the page carries from the look to the change.
  def carried = css_select("form[action='#{apply_import_path}'] input[name=reading]").first["value"]

  test "the board leads to the import" do
    get root_path
    assert_select "a[href=?][title=?][aria-label=?]", new_import_path, "Import a spreadsheet", "Import a spreadsheet" do
      assert_select "svg[aria-hidden=true]", 1
    end
  end

  test "the first page asks for the Excel file and says how to get it" do
    get new_import_path
    assert_response :success
    assert_select "h1", text: "Import a spreadsheet"
    assert_select "form[action=?][method=post][enctype='multipart/form-data'][data-turbo=false]", import_path do
      assert_select "input[type=file][name=file][accept='.xlsx'][required]", 1
      assert_select "button[type=submit]", text: "Read the file"
    end
    assert_select "main", text: /File > Download > Microsoft Excel/
    assert_select "a[href=?]", root_path, text: "GC Grind"
  end

  test "reading the file shows what would change, character by character, and saves nothing" do
    before = stored
    post import_path, params: { file: sheet }
    assert_response :success
    assert_equal before, stored

    assert_select "h1", text: "What the import would change"
    assert_select ".import-summary", text: /2 of your 2 characters would change/
    assert_select "##{dom_id(@uno, :import)}" do
      assert_select "h2", text: "UNO"
      assert_equal [ "Power: 1200K → 2000K", "Títulos: + Renak", "Props: 0 → 5 of 72" ], css_select("##{dom_id(@uno, :import)} .import-lines li").map { |line| line.text.strip }
      assert_select "details li", text: "Elmo: + Acerto Crítico, Dano Crítico, Ataque, Ataque Especial, Back Attack"
    end
    assert_select "##{dom_id(@arme, :import)} .import-lines li", text: "Power: 550K → 1350K"
    assert_select "##{dom_id(@arme, :import)} .import-lines li", text: "Brinco/Piercing: Falta → Em progresso"
    assert_select "##{dom_id(@arme, :import)} .import-lines li", text: /Gear: 0 → 14 of 17/
    assert_select "form[action=?][method=post][data-turbo-confirm=?]", apply_import_path,
                  "Change 2 characters as shown? There is no undo." do
      assert_select "input[type=hidden][name=reading]", 1
      assert_select "button[type=submit]", text: "Apply these changes"
    end
    assert_select "a[href=?]", root_path, text: "Cancel"
  end

  test "applying makes the changes that were shown and goes back to the board saying so" do
    post import_path, params: { file: sheet }
    post apply_import_path, params: { reading: carried }
    assert_redirected_to root_path
    follow_redirect!
    assert_select "#flash", text: "Imported: 2 characters changed."

    assert_equal [ 2000, "caos", %w[ renak vazio_1 ], %w[ tod ] ], [ @uno.reload.power_k, @uno.tier, @uno.titles.sort, @uno.dungeons_done ]
    assert_equal 5, @uno.pieces.find_by!(kind: "elmo").props.size
    assert_equal [ 1350, "em_progresso", 14 ], [ @arme.reload.power_k, @arme.tier, @arme.gear_count ]
    assert_equal %w[ Brinco Piercing Tornozeleira ], @arme.missing_pieces.map(&:label)
  end

  test "a sheet that says what the board has says so and offers nothing to apply" do
    post import_path, params: { file: sheet }
    post apply_import_path, params: { reading: carried }
    post import_path, params: { file: sheet }
    assert_response :success
    assert_select ".import-summary", text: /Nothing would change/
    assert_select "form[action=?]", apply_import_path, 0
    assert_select "[id^=import_character]", 0
  end

  test "what could not be read, who is not on the board and who is not in the sheet are all said" do
    create_character(name: "LIRE", position: 3)
    post import_path, params: { file: sheet({ name: "NEWBIE", power: "a lot" }) }
    assert_response :success
    assert_select ".import-problems li", text: "AT+Farm GeralMissões, A4: “a lot” is not a power, like >1300K"
    assert_select ".import-notes", text: /In the sheet and not on your board, so skipped: NEWBIE/
    assert_select ".import-notes", text: /On your board and not in the sheet, so left as they are: LIRE/
    assert_not Character.exists?(name: "NEWBIE")
  end

  test "a file that is missing, too big, not Excel or not the sheet is refused with the reason, on the first page" do
    not_excel = Tempfile.new([ "notes", ".xlsx" ]).tap { |file| file.write("CHAR;TOD") }.tap(&:close)
    refusals = {
      nil => "Choose the spreadsheet's .xlsx file first.",
      "just text" => "Choose the spreadsheet's .xlsx file first.",
      upload(not_excel.path) => "This is not an Excel file (.xlsx) that can be read.",
      upload(xlsx_file({ "Budget" => [ [ "Month" ], [ "Jan" ] ] })) => "No tab of this file has the sheet's headings (CHAR, BRINCO/PIERCING, ELMO and the others)."
    }
    before = stored

    refusals.each do |file, reason|
      post import_path, params: { file: }.compact
      assert_response :unprocessable_content
      assert_select "[role=alert]", text: reason
      assert_select "input[type=file][name=file]", 1
    end
    stub_const(ImportsController, :FILE_LIMIT, 100) do
      post import_path, params: { file: sheet }
      assert_response :unprocessable_content
      assert_select "[role=alert]", text: "That file is bigger than a sheet of the game could be."
    end
    assert_equal before, stored
  end

  test "a reading that was tampered with, is another profile's or is an hour old is not applied" do
    post import_path, params: { file: sheet }
    mine = carried
    before = stored

    other = Profile.create!(username: "other")
    theirs_uno = create_character(name: "UNO", position: 1, power_k: 7, profile: other)
    log_in other
    post apply_import_path, params: { reading: mine }
    assert_redirected_to new_import_path
    assert_equal 7, theirs_uno.reload.power_k

    log_in
    [ mine.sub(/.\z/) { |last| last == "A" ? "B" : "A" }, "nonsense", "", nil ].each do |reading|
      post apply_import_path, params: { reading: }.compact
      assert_redirected_to new_import_path
    end
    travel 61.minutes do
      post apply_import_path, params: { reading: mine }
      assert_redirected_to new_import_path
      follow_redirect!
      assert_select "[role=alert]", text: "That look at the file is no longer good. Read the file again."
    end
    assert_equal before, stored

    post apply_import_path, params: { reading: mine }
    assert_redirected_to root_path
    assert_equal 2000, @uno.reload.power_k
  end

  test "an import that cannot be saved whole saves nothing and says why" do
    reading = Rails.application.message_verifier("sheet-import").generate(
      { "profile" => profile.id, "prop_columns" => [],
        "characters" => { "UNO" => { "power_k" => 2000 }, "ARME" => { "tier" => "mitico" } } }, expires_in: 1.hour)
    before = stored
    post apply_import_path, params: { reading: }
    assert_redirected_to new_import_path
    assert_equal before, stored
    follow_redirect!
    assert_select "[role=alert]", text: "Nothing was imported: ARME: Brinco/Piercing is not included in the list."
  end
end
