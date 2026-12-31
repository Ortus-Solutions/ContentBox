---
name: contentbox-testing
description: Use this skill when writing or running ContentBox tests (tests/specs, tests/e2e) - web specs, API specs, browser smoke tests, fixtures and the common traps.
---

# ContentBox testing

## Layout

| Path | What | Base class |
|------|------|------------|
| `tests/specs/contentbox-web` | Web and service specs | `tests.resources.BaseTest` |
| `tests/specs/contentbox-api` | REST API specs | `tests.resources.BaseApiTest` |
| `tests/e2e` | Browser tests against a running site | `testbox.system.BrowserSpec` |

## Running

1. MySQL with the `contentbox` database, loaded from the dump: `tests/resources/sql/mysql/contentbox.sql`
2. A `.env` with the datasource (see `.env.template`)
3. `box run-script contentbox:install`
4. `box server start serverConfigFile="server-boxlang-cfml@1.json"` (port 8589)
5. `box testbox run runner=default` (web) and `box testbox run runner=api`

In a browser: `/tests/runner.cfm` and `/tests/runner-api.cfm`. Add `?fwreinit=true` after code changes.

## The database comes from the SQL dump

CI loads the dump, it does not run migrations. A new table, column or seed row needs **both** a migration in
`modules/contentbox/migrations` and the same change in `tests/resources/sql/mysql/contentbox.sql`.

## Fixtures and helpers

- `withRollback( () => { ... } )` runs a spec in a transaction that is rolled back.
- API specs: `loginUser()` returns `{ user, token }`; `setup()` sends the token on the next request.
- Call `setup()` in `beforeEach()` so requests do not leak into each other.

## End to end tests use BX Playwright

Write them in BoxLang with TestBox `BrowserSpec` (`tests/e2e/SmokeSpec.bx`). Do not add JavaScript Playwright.

## Traps

- `server` and `url` are scopes in CFML source. `var server = ...` or `var url = ...` will not do what you
  expect: use `mailServer`, `route`.
- `new( properties )` skips fields outside the entity's population list. Set those with their setters.
- Security fixes need a spec that fails without the fix, including the permission-less caller.
