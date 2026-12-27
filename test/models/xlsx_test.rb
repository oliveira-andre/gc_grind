require "test_helper"
require "support/xlsx_file"

class XlsxTest < ActiveSupport::TestCase
  include XlsxFile

  test "reads text, numbers, ticks and the results of formulas, cell by cell" do
    path = xlsx_file({ "Geral" => { "A1" => "CHAR", "B1" => "ILUSÕES", "A2" => "UNO", "B2" => "OK", "C2" => 600, "D2" => 0.07,
                                    "E2" => true, "F2" => false, "G2" => { formula: "COUNTIF(A1:A2,1)/5", result: 0.8 },
                                    "H2" => { formula: 'A1&"/72"', result: "66/72" } } })
    sheet = Xlsx.read(path).first
    assert_equal "Geral", sheet.name
    assert_equal({ "A" => "CHAR", "B" => "ILUSÕES" }, sheet.row(1))
    assert_equal({ "A" => "UNO", "B" => "OK", "C" => "600", "D" => "0.07", "E" => "TRUE", "F" => "FALSE", "G" => "0.8",
                   "H" => "66/72" }, sheet.row(2))
    assert_equal [ "OK", nil, nil ], [ sheet.cell("B", 2), sheet.cell("Z", 2), sheet.cell("A", 9) ]
    assert_equal [ 1, 2 ], sheet.row_numbers
  end

  test "the tabs come in the workbook's order, each saying whether it is hidden" do
    path = xlsx_file({ "AT+Farm" => { "A1" => "x" }, "Props Itens" => { "B4" => "Peça" }, "Old" => { "A1" => "y" } }, hidden: [ "Old" ])
    sheets = Xlsx.read(path)
    assert_equal [ [ "AT+Farm", false ], [ "Props Itens", false ], [ "Old", true ] ], sheets.map { |sheet| [ sheet.name, sheet.hidden ] }
    assert_equal "Peça", sheets[1].cell("B", 4)
  end

  test "text keeps its accents and loses the spaces around it; a cell with nothing but spaces is empty" do
    sheet = Xlsx.read(xlsx_file({ "Geral" => { "A1" => " ", "B1" => "DECANE ", "C1" => "  Máscara", "D1" => "" } })).first
    assert_equal({ "B" => "DECANE", "C" => "Máscara" }, sheet.row(1))
  end

  test "columns past Z are found, and a row with nothing in it is not a row" do
    sheet = Xlsx.read(xlsx_file({ "Geral" => { "AA1" => "CAPA", "AB1" => "ÉPICA", "A5" => "UNO" } })).first
    assert_equal [ "CAPA", "ÉPICA" ], [ sheet.cell("AA", 1), sheet.cell("AB", 1) ]
    assert_equal [ 1, 5 ], sheet.row_numbers
    assert_equal({}, sheet.row(3))
  end

  test "text written into the cell itself, or in several runs, is read whole" do
    main = XlsxFile::NAMESPACE
    path = zip_file(
      "xl/workbook.xml" => %(<workbook xmlns="#{main}" xmlns:r="#{XlsxFile::RELATIONSHIPS}"><sheets><sheet name="Geral" sheetId="1" r:id="rId1"/></sheets></workbook>),
      "xl/_rels/workbook.xml.rels" => %(<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Target="/xl/worksheets/sheet1.xml"/></Relationships>),
      "xl/sharedStrings.xml" => %(<sst xmlns="#{main}"><si><r><t>EM </t></r><r><t>PROGRESSO</t></r></si></sst>),
      "xl/worksheets/sheet1.xml" => %(<worksheet xmlns="#{main}"><sheetData><row r="1"><c r="A1" t="inlineStr"><is><t>CAOS</t></is></c><c r="B1" t="s"><v>0</v></c><c r="C1" s="4"/></row></sheetData></worksheet>))
    sheet = Xlsx.read(path).first
    assert_equal [ "Geral", false ], [ sheet.name, sheet.hidden ]
    assert_equal({ "A" => "CAOS", "B" => "EM PROGRESSO" }, sheet.row(1))
  end

  test "a workbook without shared text is read all the same" do
    main = XlsxFile::NAMESPACE
    path = zip_file(
      "xl/workbook.xml" => %(<workbook xmlns="#{main}" xmlns:r="#{XlsxFile::RELATIONSHIPS}"><sheets><sheet name="N" sheetId="1" r:id="rId1"/></sheets></workbook>),
      "xl/_rels/workbook.xml.rels" => %(<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Target="worksheets/sheet1.xml"/></Relationships>),
      "xl/worksheets/sheet1.xml" => %(<worksheet xmlns="#{main}"><sheetData><row r="1"><c r="A1"><v>7</v></c></row></sheetData></worksheet>))
    assert_equal "7", Xlsx.read(path).first.cell("A", 1)
  end

  test "a file that is not an Excel workbook is refused, whatever it is" do
    not_a_zip = Tempfile.new([ "notes", ".xlsx" ]).tap { |file| file.write("CHAR;TOD\nUNO;OK\n") }.tap(&:close)
    some_zip = zip_file("readme.txt" => "hello")
    without_its_sheet = zip_file(
      "xl/workbook.xml" => %(<workbook xmlns="#{XlsxFile::NAMESPACE}" xmlns:r="#{XlsxFile::RELATIONSHIPS}"><sheets><sheet name="N" sheetId="1" r:id="rId1"/></sheets></workbook>),
      "xl/_rels/workbook.xml.rels" => %(<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Target="worksheets/sheet1.xml"/></Relationships>))
    broken = zip_file("xl/workbook.xml" => "<workbook><sheets>", "xl/_rels/workbook.xml.rels" => "<Relationships/>")

    [ not_a_zip.path, some_zip, without_its_sheet, broken, "/no/such/file.xlsx" ].each do |path|
      error = assert_raises(Xlsx::Unreadable, path) { Xlsx.read(path) }
      assert_equal "This is not an Excel file (.xlsx) that can be read.", error.message
    end
  end

  # The file comes from whoever can reach the app, so what it may make the app unpack and keep is bounded.
  test "a part of the workbook that is far too big is refused instead of read" do
    path = xlsx_file({ "Geral" => { "A1" => "x" * 2000 } })
    assert_equal 2000, Xlsx.read(path).first.cell("A", 1).size
    stub_const(Xlsx, :PART_LIMIT, 1000) do
      assert_raises(Xlsx::Unreadable) { Xlsx.read(path) }
    end
  end

  test "a part that unpacks to more than the file says it does is still refused" do
    path = understate_sizes(xlsx_file({ "Geral" => { "A1" => "x" * 5000 } }), says: 10)
    Zip::File.open(path) { |zip| assert_equal 10, zip.find_entry("xl/sharedStrings.xml").size }

    checked = Zip.validate_entry_sizes
    Zip.validate_entry_sizes = false # Without the library's own check, the reader's limit is all there is.
    stub_const(Xlsx, :PART_LIMIT, 1000) do
      assert_raises(Xlsx::Unreadable) { Xlsx.read(path) }
    end
  ensure
    Zip.validate_entry_sizes = checked
  end

  test "parts that are each small enough but too much together are refused" do
    path = xlsx_file({ "One" => { "A1" => 1 }, "Two" => { "A1" => 2 }, "Three" => { "A1" => 3 } })
    assert_equal 3, Xlsx.read(path).size
    stub_const(Xlsx, :WORKBOOK_LIMIT, 600) do
      assert_raises(Xlsx::Unreadable) { Xlsx.read(path) }
    end
  end

  test "more tabs than a sheet of ours could have are refused" do
    path = xlsx_file({ "One" => { "A1" => 1 }, "Two" => { "A1" => 2 }, "Three" => { "A1" => 3 } })
    stub_const(Xlsx, :SHEETS_LIMIT, 2) do
      assert_raises(Xlsx::Unreadable) { Xlsx.read(path) }
    end
  end

  test "two tabs made of the same part are refused" do
    main = XlsxFile::NAMESPACE
    path = zip_file(
      "xl/workbook.xml" => %(<workbook xmlns="#{main}" xmlns:r="#{XlsxFile::RELATIONSHIPS}"><sheets><sheet name="A" sheetId="1" r:id="rId1"/><sheet name="B" sheetId="2" r:id="rId2"/></sheets></workbook>),
      "xl/_rels/workbook.xml.rels" => %(<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Target="/xl/worksheets/sheet1.xml"/></Relationships>),
      "xl/worksheets/sheet1.xml" => %(<worksheet xmlns="#{main}"><sheetData><row r="1"><c r="A1"><v>7</v></c></row></sheetData></worksheet>))
    assert_raises(Xlsx::Unreadable) { Xlsx.read(path) }
  end

  test "a cell with more text than a spreadsheet cell holds is refused" do
    path = xlsx_file({ "Geral" => { "A1" => "x" * 11, "A2" => { formula: "A1", result: "y" * 11 } } })
    stub_const(Xlsx, :CELL_LIMIT, 11) { assert_equal 11, Xlsx.read(path).first.cell("A", 2).size }
    stub_const(Xlsx, :CELL_LIMIT, 10) { assert_raises(Xlsx::Unreadable) { Xlsx.read(path) } }
    only_text = xlsx_file({ "Geral" => { "A1" => "x" * 11 } })
    stub_const(Xlsx, :CELL_LIMIT, 10) { assert_raises(Xlsx::Unreadable) { Xlsx.read(only_text) } }
  end

  test "more cells than a sheet of ours could have are refused, however little each holds" do
    path = xlsx_file({ "One" => { "A1" => "same", "A2" => "same" }, "Two" => { "A1" => "same", "B1" => "same" } })
    stub_const(Xlsx, :CELLS_LIMIT, 4) { assert_equal 2, Xlsx.read(path).size }
    stub_const(Xlsx, :CELLS_LIMIT, 3) { assert_raises(Xlsx::Unreadable) { Xlsx.read(path) } }
  end

  test "a cell placed beyond the last column or row a spreadsheet has is refused" do
    main = XlsxFile::NAMESPACE
    workbook = lambda do |ref|
      zip_file(
        "xl/workbook.xml" => %(<workbook xmlns="#{main}" xmlns:r="#{XlsxFile::RELATIONSHIPS}"><sheets><sheet name="N" sheetId="1" r:id="rId1"/></sheets></workbook>),
        "xl/_rels/workbook.xml.rels" => %(<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Target="worksheets/sheet1.xml"/></Relationships>),
        "xl/worksheets/sheet1.xml" => %(<worksheet xmlns="#{main}"><sheetData><row r="1"><c r="#{ref}"><v>7</v></c></row></sheetData></worksheet>))
    end

    assert_equal "7", Xlsx.read(workbook.call("XFD1048576")).first.cell("XFD", 1_048_576)
    [ "AAAA1", "A#{"9" * 8}", "#{"Z" * 500}1", "A0", "a1", "A", "7" ].each do |ref|
      assert_raises(Xlsx::Unreadable, ref) { Xlsx.read(workbook.call(ref)) }
    end
  end

  test "text used by many cells is kept once" do
    sheet = Xlsx.read(xlsx_file({ "Geral" => { "A1" => " FALTA ", "A2" => " FALTA ", "B7" => " FALTA " } })).first
    cells = [ sheet.cell("A", 1), sheet.cell("A", 2), sheet.cell("B", 7) ]
    assert_equal [ "FALTA" ], cells.uniq
    assert cells.all? { |text| text.equal?(cells.first) && text.frozen? }
  end

  private
    # Rewrites the sizes a zip claims for its parts, in each part's own header and in the directory at the end, as a
    # file made to mislead would have them.
    def understate_sizes(path, says:)
      bytes = File.binread(path)
      { "PK\x03\x04".b => 22, "PK\x01\x02".b => 24 }.each do |signature, offset|
        at = -1
        bytes[at + offset, 4] = [ says ].pack("V") while (at = bytes.index(signature, at + 1))
      end
      File.binwrite(path, bytes)
      path
    end
end
