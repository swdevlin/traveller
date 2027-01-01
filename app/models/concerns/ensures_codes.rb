# frozen_string_literal: true

# For lookup tables with a unique `code`, whose rows are added as imported data mentions them.
#
# Subsector jobs run side by side, so two can find the same code missing. find_or_create_by! does not survive that: the
# slower job fails the uniqueness validation, which it does not rescue. Here the database skips a code it already has.
module EnsuresCodes
  extend ActiveSupport::Concern

  class_methods do
    # Adds the codes that are missing, each named after itself, and leaves existing rows alone. Sorted so that jobs
    # adding the same codes wait for each other rather than deadlock.
    def ensure_codes(codes, **attributes)
      rows = codes.compact_blank.uniq.sort.map { |code| { code: code, name: code, **attributes } }
      insert_all(rows, unique_by: :code) if rows.any?
    end

    def find_or_ensure_code(code)
      find_by(code: code) || begin
        ensure_codes([code])
        find_by!(code: code)
      end
    end
  end
end
