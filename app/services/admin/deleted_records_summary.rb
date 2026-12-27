module Admin
  class DeletedRecordsSummary
    WINDOW = 30.days

    def self.call
      new.call
    end

    def call
      {
        recipes: counts_for(Recipe),
        categories: counts_for(Category),
        ingredients: counts_for(Ingredient),
        units: counts_for(Unit)
      }
    end

    private

    def counts_for(scope)
      relation = scope.unscoped.deleted
      {
        recent: relation.where("deleted_at >= ?", WINDOW.ago).count,
        aged: relation.where("deleted_at < ?", WINDOW.ago).count
      }
    end
  end
end
