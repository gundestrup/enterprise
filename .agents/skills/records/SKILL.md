---
name: records
description: Change models, migrations and stored data in this app - soft delete and restore, slugs (friendly_id), stored counts (counter_culture), feed order (positioning), Action Text descriptions. Use when adding or changing a model, column, migration, association, callback, default scope, counter or slug, when deleting or restoring records, or when writing a script or console command that changes data.
---

# Records

How the parts work is in [Architecture](../../../docs/ARCHITECTURE.md#models).
This is what to do, and what goes wrong.

## Deleting

Recipes, meals, ingredients, categories and units include `SoftDeletable`. Feeds
and users do not: `destroy` removes them.

| Call | Effect |
| ---- | ------ |
| `record.destroy`, `record.delete`, `record.soft_delete` | Sets `deleted_at` by saving, so counters follow. No validation and no destroy callbacks |
| `Recipe.where(...).destroy_all` | Soft deletes each record |
| `Recipe.delete_all` (on the class) | Sets `deleted_at` with SQL. **Counters are not updated** |
| `Recipe.where(...).delete_all` (on a relation) | **Removes the rows for good**, without callbacks |
| `record.permanent_delete` | Removes the row and runs the destroy callbacks. `false` when one refuses; the reason is in `errors` |
| `record.restore` | Clears `deleted_at`. `Recipe#restore` also brings back its category and ingredients |

- `dependent: :restrict_with_error` and `before_destroy` only stop
  `permanent_delete`. A soft delete ignores them, so the controller must check
  first, as `CategoriesController#destroy` does.
- Default scopes hide deleted records, also through associations. Use
  `Model.unscoped` to reach them, and `Model.unscoped.deleted` for a list of them.
  `unscoped` drops the default order too.
- A deleted record keeps its name and slug: creating another with that name fails
  with "has already been taken".
- A meal is a join row without a restore page, so `MealsController` removes it with
  `permanent_delete`.

## Slugs

- `include Sluggable` gives `friendly_id :name` with finders, so `find("leek-soup")`
  works. Controllers write `scope.friendly.find(params[:id])`.
- Renaming a record changes its address. The old one is kept in `friendly_id_slugs`
  (FriendlyId's `history`) and still finds the record; `redirect_to_current_address` on
  the show page sends the visitor on. A new controller needs that line too.
- An address that a record had before is not given to another record.
- Imported records have no history row until they are renamed. `Sluggable` allows for
  that, so do not remove its `before_update` or `scope_for_slug_generator`.
- Slugs have the Danish spelling in every language: `Rødgrød` becomes `roedgroed`.
  Build one with the model, not with `parameterize`, which follows the language of the
  request.
- Two names with the same slug: the later one gets a UUID at its end.
- `to_param` gives the stored slug, so that the form of a refused rename still leads to
  the record.
- Words in `config/initializers/friendly_id.rb`, such as `new` and `admin`, are
  refused with "Name is reserved". Add the word when you add a collection route, such as
  `/recipes/search`: a record with the same slug could not be opened.
  `test/models/sluggable_test.rb` fails when one is missing.

## Stored counts

`counter_culture` keeps two columns on each parent: `recipes_count` (with deleted
ones) and `recipes_active_count` (without). Show the active one.

- A conditional counter needs both `column_name:` (a lambda) and `column_names:`
  (for repairs). Copy an existing pair in `app/models/recipe.rb`.
- `update_all`, `update_columns`, `insert_all` and plain SQL skip the counters.
  Save record by record, or run `Admin::Maintenance.update_counters` afterwards.
- `Ingredient.recipes_active_count` also leaves out meals of deleted recipes, which
  `counter_culture` cannot do; `Ingredient.refresh_active_counts` sets it.
- Add `touch: true` when a cached list shows the count
  ([page-caching](../page-caching/SKILL.md)).

## Order of feeds

`Feed` is `positioned`. Move one with `feed.update(position: :first)`, `:last`,
`{ before: other }` or `{ after: other }`; the gem moves the others. It uses zero and
negative numbers while it works, so do not validate or write `position` yourself.
`Unit` also has a `position` column, but that is an ordinary number.

## Migrations

- Generate them (`bin/rails generate migration`) and commit `db/schema.rb`. A new
  database is loaded from the schema. `20261216081418_create_schema.rb` stands for all
  older migrations; keep its number, and never change it.
- During a deploy the old version runs against the migrated database for a few
  seconds. Remove a column one deploy after the code stops using it.
- Give a name column `collation: "NOCASE"` and a unique index, as in the others.
  There are no foreign keys between the app's own tables.
- `db/error_dashboard_migrate` and `db/error_dashboard_schema.rb` belong to the
  `rails_error_dashboard` gem and its own database. Do not edit them; new
  ones come with an update of the gem ([steps](../../../docs/DEPENDENCIES.md#ruby-gems-runtime)).
- `db/schema.rb` cannot hold a trigger or a custom SQL function. Do not use
  `unicode_lower` in an index.

## Adding a column

1. Migration, then the validation in the model.
2. `params.expect` in the controller, and the field in `_form.html.erb`.
3. Its name in both `config/locales/models.*.yml` files. `test/i18n_test.rb` fails
   when a validated field has no name.
4. The page that shows it. If that part is cached, check the key.
5. If recipes should be found by it, see [recipe-search](../recipe-search/SKILL.md).

## Adding a model with soft delete

Copy `Unit` and everything named after it. These places list the models by hand:

- `Admin::Cleanup::MODELS` and `Admin::DeletedRecordsSummary`, with its card in
  `app/views/admin/site_settings/_deleted_records_card.html.erb`
- `Admin::Maintenance::SLUGGED` and the slug tasks in `lib/tasks/maintenance.rake`
- `SitemapsController`, if its pages are public
- `admin_requests` and `snapshot` in `test/integration/access_control_test.rb`
- `config/locales`: names in `models.*.yml`, `common.items` in `app.*.yml`
- `EveryControlTest` in `test/system/every_control_test.rb`, so that its pages are
  visited

## Check

`bin/rails test test/models test/services test/integration/restore_test.rb`, then all of
`bin/rails test`.
