class AddBasicToIngredients < ActiveRecord::Migration[8.1]
  # Basics, such as salt and water, are not counted as missing when recipes are
  # found by their ingredients. An administrator can change which they are.
  def change
    add_column :ingredients, :basic, :boolean, default: false, null: false

    reversible do |direction|
      direction.up do
        execute "UPDATE ingredients SET basic = 1 WHERE lower(name) IN ('salt', 'vand', 'is', 'water', 'ice')"
      end
    end
  end
end
