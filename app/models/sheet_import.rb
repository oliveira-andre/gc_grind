# What the player's spreadsheet says about each character, in the app's own terms. The tabs and the columns are found
# by their headings, so a tab may be renamed and a column moved. An empty cell says nothing; a cell that cannot be
# read is named among the problems and says nothing either.
#
# The main tab has a row a character under the headings CHAR, BRINCO/PIERCING, ELMO and so on, and further down a
# second block (Frag Infinito, TITULO, CRISTAIS). The props tab has fifteen rows a character under Personagem and Peça.
# The dungeon columns are not read: the ticks of the day and the week are made in the app.
#
# The file comes from whoever can reach the app. Every tab is gone through once, cell by cell, and what the reading
# keeps is bounded: the characters, the problems, and the text quoted in a problem.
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

  CHARACTERS_LIMIT = 100 # the game has 25
  PROBLEMS_LIMIT = 100   # listed; the rest are counted
  WORD_LIMIT = 60        # no heading or word of the sheet is as long as this
  QUOTE_LIMIT = 40       # of a cell's text or a tab's name in a problem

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
    @unlisted = 0
    @keys = {}.compare_by_identity
  end

  def reading
    main = @sheets.find { |sheet| heading_row(sheet, "CHAR", "BRINCO PIERCING") } or raise NotTheSheet
    read_main(main)

    if (props = @sheets.find { |sheet| heading_row(sheet, "PERSONAGEM", "PECA") })
      read_props(props)
    else
      @problems << "No tab with the headings Personagem and Peça: props are left as they are"
    end
    @problems << "And #{@unlisted} more cells that could not be read." if @unlisted.positive?

    Reading.new(characters: @characters, prop_columns: @prop_columns, problems: @problems)
  end

  private
    # Worked out once for each text, however many cells share it, and not at all for text too long to be a word of
    # the sheet's.
    def key(text)
      @keys[text] ||= text.size > WORD_LIMIT ? "" : self.class.key(text)
    end

    def heading_row(sheet, *headings)
      sheet.row_numbers.find { |row| (headings - sheet.row(row).values.map { |text| key(text) }).empty? }
    end

    def headings(sheet, row) = sheet.row(row).transform_values { |text| key(text) }

    def number(column) = column.each_char.reduce(0) { |sum, letter| sum * 26 + letter.ord - 64 }

    def name_of(text)
      return if text.nil? || text.size > WORD_LIMIT

      name = text.upcase
      OTHER_NAMES.fetch(name, name)
    end

    # What is said of the character so far. Nothing, and nothing is kept, for a character past the limit.
    def said_of(name)
      return @characters[name] if @characters.key?(name)
      return @characters[name] = {} if @characters.size < CHARACTERS_LIMIT

      @problems << "The sheet has more than #{CHARACTERS_LIMIT} characters: the ones after #{@characters.keys.last} are not read" unless @full
      @full = true
      {}
    end

    def problem(sheet, column, row, message)
      if @problems.size < PROBLEMS_LIMIT
        @problems << "#{sheet.name.truncate(QUOTE_LIMIT)}, #{column}#{row}: #{message}"
      else
        @unlisted += 1
      end
      nil
    end

    def quoted(text) = "“#{text.truncate(QUOTE_LIMIT)}”"

    def piece_for(heading)
      @pieces ||= Catalog::PIECES.index_by { |piece| key(piece.label) }
      @pieces[heading] || @pieces[heading.delete_suffix("S")] # "Escudos" in the props tab
    end

    # The block of a row a character: power, the grade, and which pieces the character has.
    def read_main(sheet)
      top = heading_row(sheet, "CHAR", "BRINCO PIERCING")
      columns = headings(sheet, top)
      names, grade, power = columns.key("CHAR"), columns.key("BRINCO PIERCING"), columns.key("ATAK TOTAL")
      first = columns.keys.map { |column| number(column) }.min
      gear = columns.transform_values { |heading| piece_for(heading) }.compact
      rows = sheet.row_numbers.select { |row| row > top }
      below = rows.find { |row| (headings(sheet, row).values & BLOCKS).any? }
      seen = Set.new

      rows.each do |row|
        break if below && row >= below

        cells = sheet.row(row)
        name = name_of(cells[names]) or next
        next problem(sheet, names, row, "#{name} is in the sheet twice; the first row is the one read") unless seen.add?(name)

        said = said_of(name)
        # The power has no heading of its own in the new sheet: it is the column before the first heading.
        beside = power || cells.keys.find { |column| number(column) < first }
        cells.each do |column, text|
          if column == grade then read_grade(sheet, column, row, text, said)
          elsif column == beside then read_power(sheet, column, row, text, said)
          elsif gear.key?(column) then (said["owned"] ||= {})[gear[column].key] = NO.exclude?(key(text))
          end
        end
      end

      read_block_below(sheet, below, rows) if below
    end

    def read_power(sheet, column, row, text, said)
      power = text.gsub(/\s/, "")[/\A>?(\d+(?:[.,]\d+)?)K?\z/i, 1]&.tr(",", ".")&.to_f&.round if text.size <= WORD_LIMIT

      if power && Character::POWER_K_RANGE.cover?(power)
        said["power_k"] = power
      else
        problem(sheet, column, row, "#{quoted(text)} is not a power, like >1300K")
      end
    end

    def read_grade(sheet, column, row, text, said)
      tier = Catalog::TIERS.find { |entry| key(entry.label) == key(text) }
      unless tier
        grades = Catalog::TIERS.map(&:label).to_sentence(last_word_connector: " and ")
        return problem(sheet, column, row, "#{quoted(text)} is not one of #{grades}")
      end

      said["tier"] = tier.key
      %w[ brinco piercing ].each { |piece| (said["owned"] ||= {})[piece] = GRADES_HAD.include?(tier.key) }
    end

    # The block below: every heading in BLOCKS has the names under it, and the columns up to the next one are its own.
    def read_block_below(sheet, top, rows)
      titles = Catalog::TITLES.index_by { |title| key(title.label) }
      readers = {} # column => [ the column of its names, what it holds ]
      names = block = nil

      headings(sheet, top).sort_by { |column, _| number(column) }.each do |column, heading|
        if BLOCKS.include?(heading)
          names, block = column, heading
          next
        end

        what = case [ block, heading ]
        in [ "FRAG INFINITO", "QUANTIDADE" ] then :frag_infinito
        in [ "CRISTAIS", "MISSOES" ] then :missoes
        in [ "TITULO", _ ] then titles[heading]
        else nil
        end
        readers[column] = [ names, what ] if what
      end

      rows.each do |row|
        next unless row > top

        cells = sheet.row(row)
        cells.each do |column, text|
          names, what = readers[column]
          name = name_of(cells[names]) if what
          next unless name

          case what
          when :frag_infinito then read_frag_infinito(sheet, column, row, text, said_of(name))
          when :missoes then yes_or_no(sheet, column, row, text) { |done| said_of(name)["cristais_missoes"] = done }
          else yes_or_no(sheet, column, row, text) { |done| (said_of(name)["titles"] ||= {})[what.key] = done }
          end
        end
      end
    end

    def read_frag_infinito(sheet, column, row, text, said)
      return if NO.include?(key(text))

      amount = text[/\A\d+(?:\.\d+)?\z/]&.to_f&.round if text.size <= WORD_LIMIT
      if amount && Character::FRAG_INFINITO_RANGE.cover?(amount)
        said["frag_infinito"] = amount
      else
        problem(sheet, column, row, "#{quoted(text)} is not a number")
      end
    end

    def yes_or_no(sheet, column, row, text)
      if YES.include?(key(text)) then yield true
      elsif NO.include?(key(text)) then yield false
      else problem(sheet, column, row, "#{quoted(text)} is neither OK nor FALTA or X")
      end
    end

    # The props tab: the character's name is written once, beside the first of its pieces.
    def read_props(sheet)
      top = heading_row(sheet, "PERSONAGEM", "PECA")
      columns = headings(sheet, top)
      names, pieces = columns.key("PERSONAGEM"), columns.key("PECA")
      props = columns.transform_values { |heading| Catalog::PROPS.find { |prop| key(prop.label) == heading } }.compact
      @prop_columns = props.values.map(&:key).uniq
      name = nil

      sheet.row_numbers.each do |row|
        next unless row > top

        cells = sheet.row(row)
        name = name_of(cells[names]) || name
        label = cells[pieces]
        next if name.nil? || label.nil?

        piece = piece_for(key(label))
        next problem(sheet, pieces, row, "#{quoted(label)} is not a piece that has props") unless piece&.slots&.positive?

        had = read_piece_props(sheet, props, row, cells, piece) or next
        (said_of(name)["props"] ||= {})[piece.key] = had
      end
    end

    # The props ticked for the piece of this row, or nothing when a cell of the row cannot be taken as it is.
    def read_piece_props(sheet, props, row, cells, piece)
      can_have = Catalog.prop_keys_for(piece.key)
      readable = true

      had = cells.filter_map do |column, text|
        prop = props[column] or next
        case key(text)
        when "TRUE"
          next prop.key if can_have.include?(prop.key)

          readable = problem(sheet, column, row, "#{piece.label} has no #{prop.label}")
        when "FALSE", "N A" then nil
        else readable = problem(sheet, column, row, "#{quoted(text)} is neither TRUE nor FALSE")
        end
      end.uniq
      return unless readable
      return had if had.size <= piece.slots

      problem(sheet, props.keys.first, row, "#{piece.label} has #{had.size} props ticked and holds #{piece.slots}")
    end
end
