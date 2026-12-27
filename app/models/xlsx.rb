require "zip"

# Reads the cells of an Excel workbook (.xlsx) as Google Sheets exports it. Enough of the format for that and no more:
# text, numbers, TRUE or FALSE, and the result of a formula. Every value comes as text, without the spaces around it,
# and a cell with nothing in it is not there at all.
class Xlsx
  class Unreadable < StandardError
    def initialize(message = "This is not an Excel file (.xlsx) that can be read.") = super
  end

  # The most one part of the workbook may unpack to. The player's sheets are well under a megabyte each.
  PART_LIMIT = 20.megabytes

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
  end

  def sheets
    targets = part("xl/_rels/workbook.xml.rels").xpath("//Relationship").to_h { |link| [ link["Id"], link["Target"] ] }
    strings = shared_strings

    part("xl/workbook.xml").xpath("//sheets/sheet").map do |sheet|
      target = targets.fetch(sheet["id"]).delete_prefix("/")
      Sheet.new(name: sheet["name"], hidden: sheet["state"].in?(%w[ hidden veryHidden ]),
                rows: rows(part(target.start_with?("xl/") ? target : "xl/#{target}"), strings))
    end
  end

  private
    def part(name)
      entry = @zip.find_entry(name) or raise Unreadable
      raise Unreadable if entry.size > PART_LIMIT

      # Strict: a part that is not well-formed is refused, not guessed at. Without namespaces the tags are plain names.
      Nokogiri::XML(entry.get_input_stream.read) { |config| config.strict.nonet }.tap(&:remove_namespaces!)
    end

    # Text is kept once, in a list of its own, and the cells point into it.
    def shared_strings
      return [] unless @zip.find_entry("xl/sharedStrings.xml")

      part("xl/sharedStrings.xml").xpath("//si").map { |item| item.xpath(".//t").map(&:text).join }
    end

    def rows(sheet, strings)
      sheet.xpath("//sheetData/row/c").each_with_object({}) do |cell, rows|
        text = value(cell, strings).to_s.strip
        next if text.empty?

        column, row = cell["r"].to_s.match(/\A([A-Z]+)(\d+)\z/)&.captures || raise(Unreadable)
        (rows[row.to_i] ||= {})[column] = text
      end
    end

    def value(cell, strings)
      stored = cell.at_xpath("v")&.text

      case cell["t"]
      when "s" then strings.fetch(Integer(stored))
      when "inlineStr" then cell.xpath("is//t").map(&:text).join
      when "b" then stored == "1" ? "TRUE" : "FALSE"
      else stored
      end
    end
end
