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

  test "a part of the workbook that is far too big is refused instead of read" do
    path = xlsx_file({ "Geral" => { "A1" => "x" * 2000 } })
    stub_const(Xlsx, :PART_LIMIT, 1000) do
      assert_raises(Xlsx::Unreadable) { Xlsx.read(path) }
    end
  end
end
