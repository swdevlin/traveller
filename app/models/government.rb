class Government < ApplicationRecord
  include TouchesStarSystems

  BALKANISED = 7

  after_commit { UwpReferenceTables.expire }

  validates :code,
            presence: true,
            uniqueness: true,
            numericality: {
              only_integer: true,
              greater_than_or_equal_to: 0
            }
end
