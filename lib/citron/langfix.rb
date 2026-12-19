module Citron
  # The LangFix v4 table (build/langfix.bin) penalizes scripts that the
  # detected language practically never uses. All Cyrillic tokens share one
  # class there, so an answer in Ukrainian can drift into Russian or Belarusian
  # words without any penalty. Three more classes apply the same rule to
  # letters that only one of these languages uses:
  #
  #   18  ы э ъ ё, and a few whole Russian function words: penalized in Ukrainian
  #   19  ў, or letters of both sides in one token: penalized in Ukrainian and Russian
  #   20  і ї є ґ: penalized in Russian
  #
  # The penalty is the one the table gives a script that a language never uses.
  # CITRON_LANGFIX_LETTERS=0 keeps the three classes equal to Cyrillic.
  module LangFix
    CLASSES = 21 # LANGFIX_CLASSES in shaders/qwen4_ops.glsl and tile_matvec.comp
    TABLE_CLASSES = 18
    LANGUAGES = %w[ar bn cs de el en es fa fi fr he hi hr hu id it ja ko nl pl pt ro ru sk th tr uk vi zh_hans zh_hant].freeze
    UK, RU, EN = %w[uk ru en].map { |l| LANGUAGES.index(l) }
    RUSSIAN, BOTH, UKRAINIAN = 18, 19, 20
    RUSSIAN_LETTERS = /[ыэъёЫЭЪЁ]/
    UKRAINIAN_LETTERS = /[іїєґІЇЄҐ]/
    BELARUSIAN_LETTERS = /[ўЎ]/
    # A token must be one of these words, optionally after a space. No
    # Ukrainian word starts with them. "и" counts only after a space, because
    # inside a word it is a Ukrainian letter.
    RUSSIAN_WORDS = %w[что чтобы только если также есть когда сейчас здесь нужно еще которая которое].freeze

    def self.letters? = ENV.fetch('CITRON_LANGFIX_LETTERS', '1') != '0'

    def self.table(model, path = File.expand_path('../../build/langfix.bin', __dir__))
      (@tables ||= {})[[model.path, path, letters?]] ||= extend_table(File.binread(path), model)
    end

    # The class of a Cyrillic token, or nil to keep it Cyrillic.
    def self.letter_class(text)
      russian, ukrainian = text.match?(RUSSIAN_LETTERS), text.match?(UKRAINIAN_LETTERS)
      return BOTH if text.match?(BELARUSIAN_LETTERS) || (russian && ukrainian)
      return RUSSIAN if russian || russian_word?(text)
      UKRAINIAN if ukrainian
    end

    def self.russian_word?(text)
      word = text.downcase
      word == ' и' || RUSSIAN_WORDS.include?(word.delete_prefix(' '))
    end

    # Layout: probe (30 x 2048), intercepts (30), class rows (classes x 30),
    # beta and the three gate parameters, then one class byte per token.
    def self.extend_table(data, model)
      head = 4 * (30 * 2048 + 30)
      rows = data.byteslice(head, TABLE_CLASSES * 120).unpack('e*').each_slice(30).to_a
      gate = data.byteslice(head + TABLE_CLASSES * 120, 16)
      ids = data.byteslice(head + TABLE_CLASSES * 120 + 16..).bytes
      cyrillic = rows.index { |r| r[UK].zero? && r[RU].zero? && r[EN].negative? }
      raise 'LangFix table has no Cyrillic class' unless cyrillic
      never = rows[cyrillic][EN]
      added = Array.new(CLASSES - TABLE_CLASSES) { rows[cyrillic].dup }
      if letters?
        added[RUSSIAN - TABLE_CLASSES][UK] = never
        added[BOTH - TABLE_CLASSES][UK] = added[BOTH - TABLE_CLASSES][RU] = never
        added[UKRAINIAN - TABLE_CLASSES][RU] = never
        pieces(model).each_with_index do |text, id|
          next unless text && ids[id] == cyrillic
          ids[id] = letter_class(text) || ids[id]
        end
      end
      [data.byteslice(0, head), (rows + added).flatten.pack('e*'), gate, ids.pack('C*')].join
    end

    # Token text from the GGUF vocabulary, which stores byte-level BPE tokens
    # with GPT-2's byte-to-character map. nil for special tokens and for
    # tokens that are not whole UTF-8 characters.
    def self.pieces(model)
      bytes = [*33..126, *161..172, *174..255]
      extra = (0..255).to_a - bytes
      decode = bytes.to_h { |b| [b, b] }.merge(extra.each_with_index.to_h { |b, i| [256 + i, b] })
      model.strings('tokenizer.ggml.tokens').map do |token|
        raw = token.force_encoding(Encoding::UTF_8).each_codepoint.map { |c| decode[c] or break }
        next unless raw
        text = raw.pack('C*').force_encoding(Encoding::UTF_8)
        text if text.valid_encoding?
      end
    end
  end

  # Each target row predicts the token after its input. Keep the phase with
  # the request so restoring a cached prompt never restores another reply's phase.
  class LangFixPhase
    def initialize(vocab, ids)
      @markers = %w[<think> </think> <|im_start|> <|im_end|>].to_h do |tag|
        [Vocab.tokens(vocab, tag).fetch(0), tag == '<think>']
      end
      marker = ids.reverse_each.find { |id| @markers.key?(id) }
      @thinking = @markers.fetch(marker, false)
    end

    def consume(id)
      @thinking = @markers.fetch(id, @thinking)
    end
  end
end
