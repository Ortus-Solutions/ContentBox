---
name: contentbox-models
description: Use this skill when changing ContentBox entities, services, queries, mementos or database migrations under modules/contentbox.
---

# ContentBox models and database

ContentBox 7 is BoxLang only, on bx-orm 2 (Hibernate 7) with cborm. Core classes are `.cfc` files with
`component` syntax.

## Queries

- Use cborm fluent criteria with `when()` for optional filters:

```js
var c = newCriteria().when( len( arguments.categoryId ), ( c ) => {
	c.joinTo( "categories", "cats" ).isEq( "cats.categoryID", categoryId );
} );
```

- Hibernate 7 is strict. You cannot sort on a collection property such as `contentVersions.createdDate`
  without joining it through an alias.
- Bind every value. Never build SQL or HQL from input.

## Mementos

- `this.memento` defines `defaultIncludes`, `defaultExcludes`, `neverInclude` and `profiles`.
- A profile (`getMemento( profile = "export" )`) is passed down to related entities that define it.
- A profile only replaces defaults: a caller's `includes` are still added.

## Migrations

- One cfmigrations file per change in `modules/contentbox/migrations`, safe to run twice (`hasTable`, `hasColumn`).
- Call `requireLowercaseGrammarOnPostgreSQL( schema )` from `util/MigrationUtils.cfm` before creating names.
- Supported databases include MySQL, PostgreSQL, SQL Server, Oracle and SQLite. Avoid vendor SQL.
- Also update `tests/resources/sql/mysql/contentbox.sql` (CI loads it instead of migrating).
