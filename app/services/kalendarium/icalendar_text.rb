module Kalendarium
  # RFC 5545 section 3.3.11. Only apply to TEXT values, never whole content lines.
  module IcalendarText
    def self.decode(value)
      # Older iCloud entries can have extra escaping between words and commas.
      # Leave paths with escaped backslashes alone, and never decode twice.
      return value unless value.include?("\\")

      unless value.match?(/\\\\(?!\\?, )/)
        value = value.gsub(/(?<=[[:alnum:]])\\{2,3}, /, ", ")
      end

      value.gsub(/\\[\\,;nN]/) do |escape|
        case escape
        when "\\n", "\\N" then "\n"
        else escape[-1]
        end
      end
    end

    def self.encode(value)
      value.gsub(/\r\n|[\r\n\\;,]/) do |character|
        case character
        when "\r\n", "\r", "\n" then "\\n"
        else "\\#{character}"
        end
      end
    end
  end
end
