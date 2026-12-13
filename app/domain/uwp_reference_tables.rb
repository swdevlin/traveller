# frozen_string_literal: true

# The Government, LawLevel and TechLevel rows, indexed by code, read from Rails.cache as one
# entry per tenant. The cache store is backed by the database, so one entry costs one query where
# loading the three tables costs three. Each model clears the entry when a row is committed; the
# expiry covers changes that skip callbacks (seeds, update_all).
#
#   tables = UwpReferenceTables.current
#   tables.governments_by_code[4]
class UwpReferenceTables
  Tables = Data.define(:governments_by_code, :law_levels_by_code, :tech_levels_by_code)

  EXPIRES_IN = 1.hour

  def self.current
    Rails.cache.fetch(cache_key, expires_in: EXPIRES_IN) do
      Tables.new(
        governments_by_code: Government.all.index_by(&:code),
        law_levels_by_code: LawLevel.all.index_by(&:code),
        tech_levels_by_code: TechLevel.all.index_by(&:code)
      )
    end
  end

  def self.expire
    Rails.cache.delete(cache_key)
  end

  def self.cache_key = ['uwp_reference_tables', Apartment::Tenant.current]
end
