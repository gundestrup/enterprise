class AddApprovedToIngredients < ActiveRecord::Migration[8.1]
  # False for one that a user added while importing a recipe, until an
  # administrator has looked at it. Those there already are approved.
  def change
    add_column :ingredients, :approved, :boolean, default: true, null: false
  end
end
