require "zip"

# Writes small Excel files the way Google Sheets exports them: text as shared strings, ticks as t="b" with 1 or 0,
# numbers as they are, and the result of a formula beside the formula.
module XlsxFile
  NAMESPACE = "http://schemas.openxmlformats.org/spreadsheetml/2006/main".freeze
  RELATIONSHIPS = "http://schemas.openxmlformats.org/officeDocument/2006/relationships".freeze

  # sheets: { "Tab name" => cells }. cells: { "B2" => "text" | 600 | 0.1 | true | false | { formula: "A1", result: "x" } },
  # or rows from A1 down as arrays, nil for an empty cell. Returns the path of a temporary file.
  def xlsx_file(sheets, hidden: [])
    strings = []
    files = { "xl/workbook.xml" => workbook_xml(sheets.keys, hidden), "xl/_rels/workbook.xml.rels" => relationships_xml(sheets.size) }
    sheets.each_value.with_index(1) do |cells, number|
      files["xl/worksheets/sheet#{number}.xml"] = sheet_xml(cells.is_a?(Array) ? grid(cells) : cells, strings)
    end
    files["xl/sharedStrings.xml"] = shared_strings_xml(strings)
    zip_file(files)
  end

  # Any files zipped together: for workbooks that are not what they should be.
  def zip_file(files)
    file = Tempfile.new([ "sheet", ".xlsx" ])
    (@xlsx_files ||= []) << file # Kept from the garbage collector until the test ends.
    Zip::OutputStream.open(file.path) do |zip|
      files.each do |name, content|
        zip.put_next_entry(name)
        zip.write(content)
      end
    end
    file.path
  end

  # Rows from A1 down, as arrays: [ [ "CHAR", "TOD" ], [ "UNO", "OK" ] ] is A1, B1, A2, B2.
  def grid(rows)
    rows.each_with_index.with_object({}) do |(row, index), cells|
      row.each_with_index { |value, column| cells["#{column_letters(column + 1)}#{index + 1}"] = value unless value.nil? }
    end
  end

  def column_letters(number)
    letters = +""
    while number.positive?
      number, remainder = (number - 1).divmod(26)
      letters.prepend((65 + remainder).chr)
    end
    letters
  end

  private
    def workbook_xml(names, hidden)
      sheets = names.each_with_index.map do |name, index|
        %(<sheet state="#{hidden.include?(name) ? "hidden" : "visible"}" name="#{escape(name)}" sheetId="#{index + 1}" r:id="rId#{index + 1}"/>)
      end
      %(<?xml version="1.0" encoding="UTF-8"?><workbook xmlns="#{NAMESPACE}" xmlns:r="#{RELATIONSHIPS}"><sheets>#{sheets.join}</sheets></workbook>)
    end

    def relationships_xml(count)
      entries = (1..count).map do |number|
        %(<Relationship Id="rId#{number}" Type="#{RELATIONSHIPS}/worksheet" Target="worksheets/sheet#{number}.xml"/>)
      end
      %(<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">#{entries.join}</Relationships>)
    end

    def sheet_xml(cells, strings)
      rows = cells.group_by { |ref, _| ref[/\d+/].to_i }.sort.map do |number, row|
        %(<row r="#{number}">#{row.map { |ref, value| cell_xml(ref, value, strings) }.join}</row>)
      end
      %(<?xml version="1.0" encoding="UTF-8"?><worksheet xmlns="#{NAMESPACE}"><sheetData>#{rows.join}</sheetData></worksheet>)
    end

    def cell_xml(ref, value, strings)
      case value
      when true, false then %(<c r="#{ref}" t="b"><v>#{value ? 1 : 0}</v></c>)
      when Numeric then %(<c r="#{ref}"><v>#{value}</v></c>)
      when Hash
        text = value[:result].is_a?(String)
        %(<c r="#{ref}"#{' t="str"' if text}><f>#{escape(value[:formula])}</f><v>#{escape(value[:result].to_s)}</v></c>)
      else
        strings << value.to_s unless strings.include?(value.to_s)
        %(<c r="#{ref}" t="s"><v>#{strings.index(value.to_s)}</v></c>)
      end
    end

    def shared_strings_xml(strings)
      items = strings.map { |text| %(<si><t xml:space="preserve">#{escape(text)}</t></si>) }
      %(<?xml version="1.0" encoding="UTF-8"?><sst xmlns="#{NAMESPACE}">#{items.join}</sst>)
    end

    def escape(text) = ERB::Util.html_escape(text)
end
