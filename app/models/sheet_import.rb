# What the player's spreadsheet says about each character, in the app's own terms. The tabs and the columns are found
# by their headings, so a tab may be renamed and a column moved. An empty cell says nothing; a cell that cannot be
# read is named among the problems and says nothing either.
#
# The main tab has a row a character under the headings CHAR, BRINCO/PIERCING, ELMO and so on, and further down a
# second block (Frag Infinito, TITULO, CRISTAIS). The props tab has fifteen rows a character under Personagem and Peça.
# The dungeon columns are not read: the ticks of the day and the week are made in the app.
class SheetImport
  class NotTheSheet < StandardError
    def initialize(message = "No tab of this file has the sheet's headings (CHAR, BRINCO/PIERCING, ELMO and the others).") = super
  end

  # characters: { "UNO" => { "power_k" => 2000, "tier" => "caos", "owned" => { "elmo" => true }, "props" => { "elmo" => [ "ataque" ] },
  # "titles" => { "renak" => true }, "cristais_missoes" => true, "frag_infinito" => 236 } }, each key only if the sheet
  # says it. prop_columns: the props the props tab has a column for.
  Reading = Data.define(:characters, :prop_columns, :problems)

  # The player's words for no. Anything else in a gear column (OK, the piece's name, a number) means the piece is had.
  NO = %w[ FALTA X ].freeze
  YES = %w[ OK ].freeze
  # With one of these grades in BRINCO/PIERCING the character has the two pieces; Falta and Em progresso are not yet.
  GRADES_HAD = %w[ epicos dimensional caos ].freeze
  # The headings of the block below. Each has the names under it and its own columns to the right.
  BLOCKS = [ "FRAG CAOS", "FRAG INFINITO", "DESMACHE", "TITULO", "CRISTAIS" ].freeze
  # The wiki's other names for three characters.
  OTHER_NAMES = { "LIME" => "HOLY", "RUFUS" => "LUPUS", "LEY" => "REY" }.freeze

  def self.read(path)
    new(Xlsx.read(path)).reading
  end

  # Capitals, no accents, no punctuation: "Calça" and "CALCA" are one heading, "FALTA." is FALTA.
  def self.key(text)
    text.to_s.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").upcase.gsub(/[^A-Z0-9]+/, " ").strip
  end

  def initialize(sheets)
    @sheets = sheets.reject(&:hidden)
    @characters = {}
    @prop_columns = []
    @problems = []
  end

  def reading
    main = @sheets.find { |sheet| heading_row(sheet, "CHAR", "BRINCO PIERCING") } or raise NotTheSheet
    read_main(main)

    if (props = @sheets.find { |sheet| heading_row(sheet, "PERSONAGEM", "PECA") })
      read_props(props)
    else
      @problems << "No tab with the headings Personagem and Peça: props are left as they are"
    end

    Reading.new(characters: @characters, prop_columns: @prop_columns, problems: @problems)
  end

  private
    def key(text) = self.class.key(text)

    def heading_row(sheet, *headings)
      sheet.row_numbers.find { |row| (headings - sheet.row(row).values.map { |text| key(text) }).empty? }
    end

    def headings(sheet, row) = sheet.row(row).transform_values { |text| key(text) }

    def number(column) = column.each_char.reduce(0) { |sum, letter| sum * 26 + letter.ord - 64 }

    def name_of(text)
      name = text.to_s.strip.upcase
      OTHER_NAMES.fetch(name, name).presence
    end

    def said_of(name) = @characters[name] ||= {}

    def problem(sheet, column, row, message)
      @problems << "#{sheet.name}, #{column}#{row}: #{message}"
      nil
    end

    def piece_for(heading)
      @pieces ||= Catalog::PIECES.index_by { |piece| key(piece.label) }
      @pieces[heading] || @pieces[heading.delete_suffix("S")] # "Escudos" in the props tab
    end

    # The block of a row a character: power, the grade, and which pieces the character has.
    def read_main(sheet)
      top = heading_row(sheet, "CHAR", "BRINCO PIERCING")
      columns = headings(sheet, top)
      names = columns.key("CHAR")
      below = sheet.row_numbers.find { |row| row > top && (headings(sheet, row).values & BLOCKS).any? }
      seen = []

      sheet.row_numbers.select { |row| row > top && (below.nil? || row < below) }.each do |row|
        name = name_of(sheet.cell(names, row)) or next
        if seen.include?(name)
          problem(sheet, names, row, "#{name} is in the sheet twice; the first row is the one read")
          next
        end
        seen << name

        said = said_of(name)
        read_power(sheet, columns, row, said)
        read_grade(sheet, columns, row, said)
        read_gear(sheet, columns, row, said)
      end

      read_block_below(sheet, below) if below
    end

    # The power has no heading of its own in the new sheet: it is the column before the first heading.
    def read_power(sheet, columns, row, said)
      first = columns.keys.map { |column| number(column) }.min
      column = columns.key("ATAK TOTAL") || sheet.row(row).keys.find { |candidate| number(candidate) < first } or return
      text = sheet.cell(column, row) or return

      power = text.gsub(/\s/, "")[/\A>?(\d+(?:[.,]\d+)?)K?\z/i, 1]&.tr(",", ".")&.to_f&.round
      if power && Character::POWER_K_RANGE.cover?(power)
        said["power_k"] = power
      else
        problem(sheet, column, row, "“#{text}” is not a power, like >1300K")
      end
    end

    def read_grade(sheet, columns, row, said)
      column = columns.key("BRINCO PIERCING")
      text = sheet.cell(column, row) or return
      tier = Catalog::TIERS.find { |entry| key(entry.label) == key(text) }
      return problem(sheet, column, row, "“#{text}” is not one of #{Catalog::TIERS.map(&:label).to_sentence(last_word_connector: " and ")}") unless tier

      said["tier"] = tier.key
      %w[ brinco piercing ].each { |piece| (said["owned"] ||= {})[piece] = GRADES_HAD.include?(tier.key) }
    end

    def read_gear(sheet, columns, row, said)
      columns.each do |column, heading|
        piece = piece_for(heading) or next
        text = sheet.cell(column, row) or next

        (said["owned"] ||= {})[piece.key] = NO.exclude?(key(text))
      end
    end

    # The block below: every heading in BLOCKS has the names under it, and the columns up to the next one are its own.
    def read_block_below(sheet, top)
      columns = headings(sheet, top)
      blocks = columns.select { |_, heading| BLOCKS.include?(heading) }
      titles = Catalog::TITLES.index_by { |title| key(title.label) }

      columns.each do |column, heading|
        names, block = blocks.select { |candidate, _| number(candidate) < number(column) }.max_by { |candidate, _| number(candidate) }
        next if names.nil? || blocks.key?(column)

        sheet.row_numbers.select { |row| row > top }.each do |row|
          name = name_of(sheet.cell(names, row)) or next
          text = sheet.cell(column, row) or next

          case [ block, heading ]
          in [ "FRAG INFINITO", "QUANTIDADE" ] then read_frag_infinito(sheet, column, row, text, said_of(name))
          in [ "CRISTAIS", "MISSOES" ] then yes_or_no(sheet, column, row, text) { |done| said_of(name)["cristais_missoes"] = done }
          in [ "TITULO", _ ] if titles[heading]
            yes_or_no(sheet, column, row, text) { |done| (said_of(name)["titles"] ||= {})[titles[heading].key] = done }
          else nil
          end
        end
      end
    end

    def read_frag_infinito(sheet, column, row, text, said)
      return if NO.include?(key(text))

      amount = text[/\A\d+(?:\.\d+)?\z/]&.to_f&.round
      if amount && Character::FRAG_INFINITO_RANGE.cover?(amount)
        said["frag_infinito"] = amount
      else
        problem(sheet, column, row, "“#{text}” is not a number")
      end
    end

    def yes_or_no(sheet, column, row, text)
      if YES.include?(key(text)) then yield true
      elsif NO.include?(key(text)) then yield false
      else problem(sheet, column, row, "“#{text}” is neither OK nor FALTA or X")
      end
    end

    # The props tab: the character's name is written once, beside the first of its pieces.
    def read_props(sheet)
      top = heading_row(sheet, "PERSONAGEM", "PECA")
      columns = headings(sheet, top)
      names, pieces = columns.key("PERSONAGEM"), columns.key("PECA")
      props = columns.filter_map { |column, heading| [ column, Catalog::PROPS.find { |prop| key(prop.label) == heading } ] }
                     .select { |_, prop| prop }.to_h
      @prop_columns = props.values.map(&:key)
      name = nil

      sheet.row_numbers.select { |row| row > top }.each do |row|
        name = name_of(sheet.cell(names, row)) || name
        label = sheet.cell(pieces, row)
        next if name.nil? || label.nil?

        piece = piece_for(key(label))
        next problem(sheet, pieces, row, "“#{label}” is not a piece that has props") unless piece&.slots&.positive?

        had = read_piece_props(sheet, props, row, piece) or next
        (said_of(name)["props"] ||= {})[piece.key] = had
      end
    end

    # The props ticked for the piece of this row, or nothing when a cell of the row cannot be taken as it is.
    def read_piece_props(sheet, props, row, piece)
      can_have = Catalog.prop_keys_for(piece.key)
      readable = true

      had = props.filter_map do |column, prop|
        text = sheet.cell(column, row) or next
        case key(text)
        when "TRUE"
          next prop.key if can_have.include?(prop.key)

          readable = problem(sheet, column, row, "#{piece.label} has no #{prop.label}")
        when "FALSE", "N A" then nil
        else readable = problem(sheet, column, row, "“#{text}” is neither TRUE nor FALSE")
        end
      end
      return unless readable
      return had if had.size <= piece.slots

      problem(sheet, props.keys.first, row, "#{piece.label} has #{had.size} props ticked and holds #{piece.slots}")
    end
end
