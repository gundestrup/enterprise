# API

Lets another program read the recipes as JSON. It cannot change anything yet.

## Keys

An administrator makes the keys: **Admin**, **View API Keys**, **New Key**. The key is shown
once; the database only has a fingerprint of it. Each key belongs to a user, and the program
can never do more than that user. A key stops working when it is revoked, after its last day,
and when its user is disabled, locked or deleted. Make one key for each program.

Send the key in the `Authorization` header, never in the address, where logs would keep it:

```bash
read -rs KEY && curl -H "Authorization: Bearer $KEY" "https://recipes.example.com/api/v1/recipes?q=soup"
```

## Addresses

| Address | Gives |
| ------- | ----- |
| `GET /api/v1/recipes` | Recipes. `q` searches as the site does, `category` takes an id or a slug |
| `GET /api/v1/recipes/:id` | One recipe, with description, nutrition and ingredients |
| `GET /api/v1/categories`, `/:id` | Categories, with the number of recipes |
| `GET /api/v1/ingredients`, `/:id` | Ingredients, with the number of recipes |
| `GET /api/v1/units`, `/:id` | Units |

`:id` is the number or the last part of the page's address, such as `leek-soup`. The number
never changes; the name in the address does when the record is renamed. `q` also works for
categories, ingredients and units.

## Answers

A list has at most 50 records. Ask for more with `page`, and for up to 100 a page with `limit`:

```json
{
  "data": [
    {
      "id": 5,
      "name": "Leek soup",
      "url": "https://recipes.example.com/recipes/leek-soup",
      "category": { "id": 9, "name": "Soups" },
      "preparation_minutes": 5,
      "work_minutes": 20,
      "servings": 4,
      "updated_at": "2026-01-02T03:04:05.000Z"
    }
  ],
  "page": 1,
  "pages": 3,
  "count": 53
}
```

One record comes alone in `data`. A recipe then also has:

```json
{
  "description": "Stir well",
  "freezeable": true,
  "nutrition": { "kcal": 250, "kj": 1046, "fat_energy": 30 },
  "ingredients": [{ "id": 4, "name": "Leek", "quantity": 1.5, "unit": "kg" }]
}
```

The description is plain text, without pictures. A value nobody filled in is `null`.

| Status | `error` | Means |
| ------ | ------- | ----- |
| 401 | `unauthorized` | No key, or one that does not work |
| 404 | `not_found` | No such record, or it is deleted |
| 429 | `too_many_requests` | More than 120 requests in a minute from one address |

## Changes to the API

Within `v1`, answers may get new fields, but none is removed or changes its meaning. Anything
else gets a new version beside it.

## For developers

`Api::BaseController` checks the key and has the limit, the errors and the pages. It sets
`current_user` to the key's owner: anything that is not public, and every later action that
changes data, must be checked against that user, as on the site. A server for the Model Context
Protocol (MCP), which lets AI assistants use the site, can be built on the same keys.
