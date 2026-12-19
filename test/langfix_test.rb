require 'minitest/autorun'
require_relative '../lib/citron/langfix'

class LangFixTest < Minitest::Test
  L = Citron::LangFix

  def test_cyrillic_letter_classes
    # Ukrainian text keeps the Cyrillic class.
    [' що', 'ми', 'и', 'ння', ' ти'].each { |t| assert_nil L.letter_class(t), t }
    assert_equal L::UKRAINIAN, L.letter_class(' і')
    assert_equal L::UKRAINIAN, L.letter_class('їх')
    assert_equal L::UKRAINIAN, L.letter_class('ґ')
    assert_equal L::RUSSIAN, L.letter_class(' вы')
    assert_equal L::RUSSIAN, L.letter_class('ъ')
    assert_equal L::RUSSIAN, L.letter_class(' её')
    assert_equal L::BOTH, L.letter_class(' ў')
    assert_equal L::BOTH, L.letter_class('ыі')
  end

  def test_whole_russian_words
    [' что', 'Что', ' Только', ' и', ' И', ' еще'].each { |t| assert_equal L::RUSSIAN, L.letter_class(t), t }
    # Inside a word "и" is a Ukrainian letter, and prefixes of Ukrainian words stay.
    ['и', 'И', ' чтоб', ' нужд', ' щоб'].each { |t| assert_nil L.letter_class(t), t }
  end

  def test_switch
    ENV['CITRON_LANGFIX_LETTERS'] = '0'
    refute L.letters?
  ensure
    ENV.delete('CITRON_LANGFIX_LETTERS')
  end
end
