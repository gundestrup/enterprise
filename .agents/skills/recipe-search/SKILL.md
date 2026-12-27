---
name: recipe-search
description: Change or debug searching in this app - the recipe full-text index (SQLite FTS5 through activerecord-searchable) and the simple name searches (containing, unicode_lower). Use when a search finds too much or too little, when adding a field to the search, when matching text regardless of case or with æ, ø and å, when search results are out of date, or when updating the activerecord-searchable gem.
---

# Recipe search

There are two kinds of search. The background is in
[Architecture](../../../docs/ARCHITECTURE.md#database).

| Search | Used for | How |
| ------ | -------- | --- |
| `Recipe.search(term)` | Recipes | FTS5 table `recipe_search_index` with name, description and ingredient names |
| `Model.containing(term, "table.column")` | Categories, units, and words of one or two letters in recipes | `unicode_lower(column) LIKE` |

## Rules

- Never write `LIKE` or `LOWER` yourself: SQLite only ignores case for A to Z, so
  `RØDGRØD` would not find `Rødgrød`. Use `containing`, which also escapes `%` and `_`.
  Name the table in the column, because searches are joined.
- `unicode_lower` is a Ruby function added to each connection by
  `config/initializers/sqlite_unicode.rb`. The `sqlite3` command does not have it, so
  do not use it in an index, a view or a trigger.
- Every word must match, in any field. The trigram tokenizer needs three letters;
  `Recipe.search` sends shorter words through `containing`. That path reads the
  description's stored HTML, so `li` also matches a list tag. Test both paths.
- A blank term gives `none` for recipes and `all` for categories and units.
- Accents count: `cafe` does not find `café`.
- `Recipe.search` returns a relation, ranked by match. Chain `includes`, `where`
  and `pagy` after it.

## When the index is updated

By callbacks after the transaction commits: saving a recipe, saving or removing a
meal, and renaming, deleting or restoring an ingredient. Not by `update_columns`,
`update_all`, `insert_all` or plain SQL. After those, run:

```bash
bin/rails runner Recipe.reindex_all
```

A change to text that the index takes from another record needs a callback there
that calls `recipe.reindex`; see `Ingredient` and `Meal`.

In a test the callbacks do run: Rails treats the test's own transaction as
committed. Inside a transaction of your own, search only after it has ended.

## Adding a field

An FTS5 table cannot be altered, and the gem raises `SchemaError` when the model and
the table differ.

1. Add `field :name, via: :method` in `app/models/recipe.rb`. The method returns
   plain text.
2. Write a migration that drops `recipe_search_index`, creates it again with every
   field and `"tokenize='trigram'"`, and runs `Recipe.reindex_all`. Copy the
   `create_virtual_table` line in `db/migrate/20261216081418_create_schema.rb`. The gem's generator
   uses the `porter` tokenizer, which is for English and does not match inside words.
3. Add the field to the short-word branch of `Recipe.search`.
4. Add a callback when the text comes from another record.

## Updating the gem

`config/initializers/searchable.rb` replaces `QueryBuilder#sanitize_query`, an
internal method of the gem, because the original strips letters outside A to Z. After
an update, check that the method still exists and is still called, and run the tests.

## Check

The search tests are in `test/controllers/recipes_controller_test.rb`. Try at least a
Danish word, a part of a longer word, a two-letter word, an ingredient's name and
the words `AND` and `OR`.
