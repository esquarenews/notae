require "stringio"

module PageTemplates
  class BuiltIn
    CATALOG = { "debug_tech_checklist" => "Debug Tech Checklist" }.freeze

    attr_reader :name

    def self.find(key)
      name = CATALOG[key]
      new(key: key, name: name) if name
    end

    def initialize(key:, name:)
      @key = key
      @name = name
    end

    def snapshot_json
      markdown = Rails.root.join("config/nota_templates/#{@key}.md").read
      parsed = Imports::ContentParser.parse(filename: "#{@key}.md", io: StringIO.new(markdown))
      sections = parsed.documents.first.blocks.slice_before { |block| block[:block_type] == "heading_2" }

      {
        "page_title" => name,
        "blocks" => sections.each_with_index.flat_map do |blocks, index|
          key = "section-#{index}"
          content = {
            "type" => "doc",
            "content" => blocks.flat_map { |block| block[:content_json].fetch("content") }
          }
          # A reference before the first checklist heading introduces the Data editor.
          content["notae_checklist_data_section"] = true if blocks.first[:block_type] == "paragraph"

          [
            {
              "key" => key,
              "block_type" => Block::CHECKLIST_SECTION_TYPE,
              "content_json" => content
            },
            {
              "key" => "#{key}-notes",
              "parent_key" => key,
              "block_type" => "paragraph"
            }
          ]
        end
      }
    end
  end
end
