class SheetImport
  # What importing a reading would change on a profile's board, and doing it. The sheet wins wherever it says
  # something; what it does not speak of stays as it is: the dungeons, the other ticks of the Progress panel, a piece
  # or a title it has no column for. Characters are matched by name. None is made and none removed.
  class Plan
    # One character that would change. lines say what, thing by thing; prop_lines, piece by piece.
    Entry = Data.define(:character, :lines, :prop_lines)

    def initialize(profile, characters:, prop_columns:)
      @profile = profile
      @said = characters
      @prop_columns = prop_columns
    end

    # In the board's order, and only the characters something would change for.
    def entries
      changes.map { |change| Entry.new(character: change.character, lines: change.lines, prop_lines: change.prop_lines) }
    end

    # In the sheet and not on the board.
    def strangers = @said.keys - board.map(&:name)

    # On the board and not in the sheet.
    def absent = board.map(&:name) - @said.keys

    # Every change or none. Says how many characters changed.
    def apply!
      Character.transaction { changes.each(&:write!).size }
    end

    private
      def board
        @board ||= @profile.characters.ordered.includes(:pieces).to_a
      end

      def changes
        @changes ||= board.select { |character| @said.key?(character.name) }
                          .map { |character| Change.new(character, @said[character.name], @prop_columns) }.select(&:any?)
      end

      # The difference between one character as it is stored and as the sheet has it.
      class Change
        attr_reader :character

        def initialize(character, said, prop_columns)
          @character, @said, @prop_columns = character, said, prop_columns
        end

        def any? = attributes.any? || pieces.any?

        def write!
          @character.update!(attributes) if attributes.any?
          pieces.each { |piece, changed| piece.update!(changed) }
        end

        def lines
          [ *value_lines, titles_line, gear_line, props_line ].compact
        end

        def prop_lines
          pieces.filter_map do |piece, changed|
            next unless changed.key?(:props)

            "#{piece.label}: #{gained_and_lost(piece.applicable_props, had(piece), changed[:props])}"
          end
        end

        private
          # The attributes that would change, with their new values.
          def attributes
            @attributes ||= @said.slice("power_k", "tier", "frag_infinito", "cristais_missoes")
                                 .reject { |name, value| @character[name] == value }
                                 .merge(titles.sort == @character.titles.sort ? {} : { "titles" => titles })
          end

          # A title the sheet says no to goes, one it says yes to comes, and the others stay.
          def titles
            @titles ||= begin
              wanted = (@said["titles"] || {}).slice(*Catalog.title_keys)
              kept = @character.titles.reject { |key| wanted[key] == false }
              kept + (Catalog.title_keys.select { |key| wanted[key] } - kept)
            end
          end

          # The pieces that would change, each with what changes: owned, props or both.
          def pieces
            @pieces ||= @character.ordered_pieces.filter_map do |piece|
              changed = {}
              owned = @said.dig("owned", piece.kind)
              changed[:owned] = owned if [ true, false ].include?(owned) && owned != piece.owned
              props = props_for(piece)
              changed[:props] = props if props && props != had(piece)
              [ piece, changed ] if changed.any?
            end
          end

          # The piece's props among the ones it can have, in the lists' order.
          def had(piece) = Catalog.prop_keys_for(piece.kind) & piece.props

          # What the sheet ticks, plus the props it has no column for while the piece has room for them.
          def props_for(piece)
            ticked = @said.dig("props", piece.kind)
            return unless ticked.is_a?(Array)

            can_have = Catalog.prop_keys_for(piece.kind)
            ticked = can_have & ticked
            beside = had(piece) - @prop_columns - ticked
            can_have & (ticked + beside.first([ piece.props_total - ticked.size, 0 ].max))
          end

          def value_lines
            { "power_k" => ->(value) { "#{value}K" },
              "tier" => ->(value) { Catalog::TIERS.find { |tier| tier.key == value }&.label || value },
              "frag_infinito" => ->(value) { value || "none" },
              "cristais_missoes" => ->(value) { value ? "yes" : "no" } }.filter_map do |name, shown|
              next unless attributes.key?(name)

              label = name == "cristais_missoes" ? "Missões" : Character.human_attribute_name(name)
              "#{label}: #{shown.call(@character[name])} → #{shown.call(attributes[name])}"
            end
          end

          def titles_line
            "Títulos: #{gained_and_lost(Catalog::TITLES, @character.titles, titles, between: ", ")}" if attributes.key?("titles")
          end

          def gear_line
            changed = pieces.select { |_, change| change.key?(:owned) }
            return if changed.empty?

            gained, lost = changed.partition { |_, change| change[:owned] }.map { |group| group.map { |piece, _| piece.label } }
            parts = [ ("+ #{gained.join(", ")}" if gained.any?), ("− #{lost.join(", ")}" if lost.any?) ].compact.join("; ")
            before = @character.gear_count
            "Gear: #{before} → #{before + gained.size - lost.size} of #{@character.gear_total} (#{parts})"
          end

          def props_line
            changed = pieces.select { |_, change| change.key?(:props) }
            return if changed.empty?

            before = @character.props_count
            after = before + changed.sum { |piece, change| [ change[:props].size, piece.props_total ].min - piece.props_count }
            "Props: #{before} → #{after} of #{@character.props_total}"
          end

          # "+ Ataque, MP; − Back Attack", in the lists' order.
          def gained_and_lost(entries, before, after, between: "; ")
            names = ->(keys) { entries.select { |entry| keys.include?(entry.key) }.map(&:label).join(", ") }
            gained, lost = after - before, before - after
            [ ("+ #{names.call(gained)}" if gained.any?), ("− #{names.call(lost)}" if lost.any?) ].compact.join(between)
          end
      end
  end
end
