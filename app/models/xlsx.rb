require "zip"

# Reads the cells of an Excel workbook (.xlsx) as Google Sheets exports it. Enough of the format for that and no more:
# text, numbers, TRUE or FALSE, and the result of a formula. Every value comes as text, without the spaces around it,
# and a cell with nothing in it is not there at all.
#
# The file comes from whoever can reach the app, so what it may make the app unpack and keep is bounded: a workbook
# past any of the limits below is refused like one that is not a workbook at all.
class Xlsx
  class Unreadable < StandardError
    def initialize(message = "This is not an Excel file (.xlsx) that can be read.") = super
  end

  # The player's sheet has three tabs, its biggest part unpacks to 200 KB, and it has 7,000 cells.
  PART_LIMIT = 5.megabytes      # what one part may unpack to
  WORKBOOK_LIMIT = 15.megabytes # what all the parts read may unpack to together
  SHEETS_LIMIT = 20
  CELLS_LIMIT = 50_000          # cells with something in them, over all the tabs
  CELL_LIMIT = 32_767           # characters in one cell: Excel's own limit
  # A cell's place: up to three letters and seven digits, as far as a spreadsheet goes (XFD1048576).
  PLACE = /\A([A-Z]{1,3})([1-9]\d{0,6})\z/

  class Sheet
    attr_reader :name, :hidden

    def initialize(name:, hidden:, rows:)
      @name, @hidden, @rows = name, hidden, rows
    end

    # Columns go by their letters and rows by their numbers, as in the sheet: cell("AB", 3).
    def cell(column, row) = @rows.dig(row, column)
    def row(number) = @rows.fetch(number, {})
    def row_numbers = @rows.keys.sort
  end

  # The tabs, in the workbook's order.
  def self.read(path)
    Zip::File.open(path.to_s) { |zip| new(zip).sheets }
  rescue Zip::Error, SystemCallError, Nokogiri::XML::SyntaxError, KeyError, ArgumentError
    raise Unreadable
  end

  def initialize(zip)
    @zip = zip
    @unpacked = 0
    @cells = 0
  end

  def sheets
    targets = part("xl/_rels/workbook.xml.rels").xpath("//Relationship").to_h { |link| [ link["Id"], link["Target"] ] }
    tabs = part("xl/workbook.xml").xpath("//sheets/sheet").map do |sheet|
      target = targets.fetch(sheet["id"]).delete_prefix("/")
      [ sheet, target.start_with?("xl/") ? target : "xl/#{target}" ]
    end
    # A tab has a part of its own: two tabs made of one part would have it read twice over.
    raise Unreadable if tabs.size > SHEETS_LIMIT || tabs.map(&:last).uniq.size < tabs.size

    strings = shared_strings
    tabs.map do |sheet, target|
      Sheet.new(name: sheet["name"], hidden: sheet["state"].in?(%w[ hidden veryHidden ]), rows: rows(part(target), strings))
    end
  end

  private
    # Reads no more than the limit whatever size the file claims for the part, and keeps count of all that was read.
    def part(name)
      entry = @zip.find_entry(name) or raise Unreadable
      raise Unreadable if entry.size > PART_LIMIT

      xml = entry.get_input_stream { |stream| stream.read(PART_LIMIT + 1) }.to_s
      @unpacked += xml.bytesize
      raise Unreadable if xml.bytesize > PART_LIMIT || @unpacked > WORKBOOK_LIMIT

      # Strict: a part that is not well-formed is refused, not guessed at. Without namespaces the tags are plain names.
      Nokogiri::XML(xml) { |config| config.strict.nonet }.tap(&:remove_namespaces!)
    end

    # Text is kept once, in a list of its own, and the cells point into it: here too each text is one object, however
    # many cells have it.
    def shared_strings
      return [] unless @zip.find_entry("xl/sharedStrings.xml")

      part("xl/sharedStrings.xml").xpath("//si").map { |item| text(item.xpath(".//t").map(&:text).join) }
    end

    def text(value)
      raise Unreadable if value.size > CELL_LIMIT

      value.strip.freeze
    end

    def rows(sheet, strings)
      sheet.xpath("//sheetData/row/c").each_with_object({}) do |cell, rows|
        value = value(cell, strings)
        next if value.blank?

        raise Unreadable if (@cells += 1) > CELLS_LIMIT
        column, row = cell["r"].to_s.match(PLACE)&.captures || raise(Unreadable)
        (rows[row.to_i] ||= {})[column] = value
      end
    end

    def value(cell, strings)
      stored = cell.at_xpath("v")&.text

      case cell["t"]
      when "s" then strings.fetch(Integer(stored))
      when "inlineStr" then text(cell.xpath("is//t").map(&:text).join)
      when "b" then stored == "1" ? "TRUE" : "FALSE"
      else stored && text(stored)
      end
    end
end
