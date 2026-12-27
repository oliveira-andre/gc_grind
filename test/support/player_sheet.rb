require "support/xlsx_file"

# Workbooks in the player's own layout: the main tab, with its block of 25 rows and the block below it, and the props
# tab with fifteen rows a character.
module PlayerSheet
  include XlsxFile

  TOP = [ nil, "ATK+AS", "CHAR", nil, "TOD", "ABISSAL", "CORE", "ILUSÕES", "VOID 1/2/3", "VOID 4", "BRINCO/PIERCING", "ANEL",
          "COLAR", "TORNOZELEIRA", "CHAR", "DIADEMA", "MASCARA", "ASAS", "FACAS", "ESCUDO", "ARMA", "ELMO", "COTA", "CALÇA",
          "LUVA", "BOTA", "CAPA", "ÉPICA" ].freeze
  BOTTOM = [ nil, nil, nil, nil, "Frag Caos", "QUANTIDADE", nil, nil, "Frag Infinito", "QUANTIDADE", "DESMACHE", "BRINCO",
             "PIERCING", "TITULO", "RENAK", "VAZIO 1", "CRISTAIS", "MISSÕES" ].freeze
  PROPS = [ "Personagem", "Peça", "Acerto Crítico", "Dano Crítico", "Ataque", "Ataque Especial", "Back Attack",
            "Progresso" ].freeze
  PIECES = [ "Elmo", "Cota", "Calça", "Luva", "Bota", "Capa", "Arma", "Diadema", "Máscara", "Asas", "Facas", "Escudos",
             "Anel", "Brinco ", "Piercing" ].freeze

  # What the sheet says about a character unless the test says otherwise.
  DEFAULTS = { power: ">1300K", grade: "ÉPICOS", anel: "BRILHANTE 3", colar: "CHAMAS INFERNAIS 1", tornozeleira: "X",
               diadema: "OK", mascara: "OK", asas: "OK", facas: "OK", escudo: "OK", arma: 0.1, elmo: 600, cota: 800,
               calca: 0.07, luva: 0.2, bota: 800, capa: 600, frag_infinito: nil, renak: "X", vazio_1: "OK", missoes: "X",
               dungeons: "FALTA", props: {} }.freeze

  # Each character is a hash: name:, then whatever differs from DEFAULTS. props: { "Elmo" => "TTFTT" } gives a piece's
  # five cells in the sheet's order, T for TRUE, F for FALSE and - for N/A; a piece not named is all FALSE.
  # Returns the path of the file.
  def player_sheet(*characters, main_tab: "AT+Farm GeralMissões", props_tab: "Props Itens", more_tabs: {}, hidden: [])
    characters = characters.map { |character| DEFAULTS.merge(character) }
    tabs = {}
    tabs[main_tab] = main_rows(characters) if main_tab
    tabs[props_tab] = props_rows(characters) if props_tab
    xlsx_file(tabs.merge(more_tabs), hidden:)
  end

  def main_rows(characters)
    top = characters.each_with_index.map do |c, index|
      [ c[:power], 61 + index, c[:name], index + 1, c[:dungeons], c[:dungeons], "ALL EPIC", c[:dungeons], c[:dungeons],
        c[:dungeons], c[:grade], c[:anel], c[:colar], c[:tornozeleira], c[:name], c[:diadema], c[:mascara], c[:asas],
        c[:facas], c[:escudo], c[:arma], c[:elmo], c[:cota], c[:calca], c[:luva], c[:bota], c[:capa], c[:name] ]
    end
    bottom = characters.map do |c|
      [ nil, nil, nil, nil, c[:name], 0, nil, nil, c[:name], c[:frag_infinito], c[:name], "X", "X", c[:name], c[:renak],
        c[:vazio_1], c[:name], c[:missoes] ]
    end
    [ TOP, *top, [], [], BOTTOM, *bottom ]
  end

  def props_rows(characters)
    blocks = characters.flat_map do |c|
      PIECES.each_with_index.map do |piece, index|
        accessory = index >= 12
        cells = (c[:props][piece.strip] || (accessory ? "FFFF-" : "FFFFF")).chars.map { |cell| { "T" => true, "F" => false }.fetch(cell, "N/A") }
        [ (c[:name] if index.zero?), piece, *cells, { formula: "COUNTIF(C5:G5,\"TRUE\")/5", result: cells.count(true) / 5.0 } ]
      end
    end
    [ [ "CONTROLE DE EQUIPAMENTOS DO VAZIO", nil, nil, nil, nil, nil, nil, nil, nil, "RESUMO DA CONTA" ],
      [ "Marque as propriedades que cada peça já possui. O progresso é calculado automaticamente." ],
      [ nil, nil, nil, nil, nil, nil, nil, nil, nil, "Personagem", "Peças 100%", "Propriedades", "Progresso" ],
      [ *PROPS, nil, "UNO", 15, "72/72", 1 ], *blocks ]
  end
end
