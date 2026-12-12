require "rails_helper"

RSpec.describe Kalendarium::IcalendarText do
  it "decodes iCalendar escapes and accepts extra escapes on legacy comma separators" do
    [ 1, 2, 3 ].each do |count|
      comma = "\\" * count + ","
      expect(described_class.decode("42 Example St\\nExampleton#{comma} VIC#{comma} Australia")).to eq(
        "42 Example St\nExampleton, VIC, Australia"
      )
    end
  end

  it "preserves literal escapes, paths, Unicode, and punctuation through a round trip" do
    text = "C:\\notes\\new\\, Café & Co; \\\\server\\Notes\nLiteral \\n, \\N and \\q"
    expect(described_class.decode(described_class.encode(text))).to eq(text)
  end

  it "writes one escape per line break and never adds physical content lines" do
    expect(described_class.encode("A\r\nB\nC\rD")).to eq('A\nB\nC\nD')
  end
end
