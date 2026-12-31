---
name: contentbox-contributing
description: Use this skill when preparing a ContentBox change for review or release - branches, Jira, changelog, versions, CI, builds and documentation.
---

# Contributing and releasing ContentBox

## Branches

| Branch | Line | Engines |
|--------|------|---------|
| `development` | 7.x | BoxLang only |
| `master` | 6.x | BoxLang, Lucee, Adobe |

Pull requests target `development`. Fix 6.x separately, against `master`, when asked.

## Every pull request

- A CONTENTBOX Jira issue, referenced in the title and changelog. Keep security ticket wording neutral.
- An entry under `## [Unreleased]` in `changelog.md`
- Tests
- Docs when behaviour changes (`ortus-docs/contentbox-docs`, `v7.x`)

## Versions

Do not bump `box.json` by hand in a feature branch. A push to `master` publishes a release; its
`prep_next_release` job bumps `development` only when both are on the same major version. A push to
`development` publishes a snapshot.

## CI

`pr.yml` runs `tests.yml` (web and API specs) and `packages.yml` (builds Express and the WAR and smoke
tests them). Never skip or disable a spec to get green.

## Build

`box task run build/Build.bx <target>` with `CONTENTBOX_BUILD_VERSION` set. Targets: `module`, `site`, `app`,
`war`, `express`, `docs`, `checksums`, `latest`, `all`.
