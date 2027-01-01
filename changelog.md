# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

* * *

## [Unreleased]

### Security

-   [CONTENTBOX-1618](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1618) - "Remember me" and two factor trusted devices are now tracked on the server: the browser holds a random token, only its hash is stored, and it is replaced on every use. Logout and password changes revoke it, and administrators can revoke one user's sessions or all of them
-   [CONTENTBOX-1621](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1621) - The media manager image editor now works only with image data sent by the browser. It no longer reads addresses or file paths from the request, saves only png, jpg and gif names inside the media disk, and encodes the file name, path, details and image metadata it shows
-   The session ID now changes on login
-   Secret settings are never shown, exported or printed by setting tags, and the encryption keys cannot be changed from the admin, the API or an import
-   Logins only redirect to addresses on the same site
-   The API only returns pending comments, and commenter email and IP, with the `COMMENTS_ADMIN` permission, including through the content endpoints
-   [CONTENTBOX-1622](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1622) - Callers who cannot edit entries, pages or content store items now get authors by name only from the API, through a `public` memento profile, and `includes` is limited to `activeContent`, `renderedContent`, `customFields`, `children`, `linkedContent` and `relatedContent`. Clients that read author IDs, emails or avatar links, or request other properties, must authenticate as an editor
-   The WordPress and BlogCFC importers use bound query parameters, and only accept a plain table prefix

### Changed

-   [CONTENTBOX-1613](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1613) - The admin is now guarded in code instead of by database security rules. Two core firewall rules (admin login and file manager) live in code and always run first, and every admin action declares its permission with `secured`. A migration deactivates the security rules ContentBox used to ship, including edited ones; your own rules are kept, but no longer apply to admin pages. The `Reset Rules` button and `securityRules.json` are gone. Editors lose site editing, the user list, permission groups, content templates and latest logins, and can now edit content store items. Reloading caches needs `RELOAD_CACHES` and reloading the application `RELOAD_MODULES`. Custom roles may need permissions added
-   [CONTENTBOX-1608](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1608) - Admin import, export, permission group changes and global password resets now require `TOOLS_IMPORT`, `TOOLS_EXPORT`, `PERMISSIONS_ADMIN` or `AUTHOR_ADMIN`. Editors no longer have access by default
-   [CONTENTBOX-1610](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1610) - Entities now control which fields submitted data can fill. Authors accept only their profile fields and comments only what a commenter writes. IDs, record flags, role and group permissions and core setting flags are set explicitly. Modules that fill those fields through `new()` or `populate()` must pass `ignoreTargetLists = true`
-   The REST API spec marks login and the public reads of entries, pages and content store items as needing no authentication, and its server is a `{siteUrl}` placeholder instead of `127.0.0.1:8589`
-   API docs are built by `box task run build/Build.bx docs` with the DocBox CLI (`bx-docbox`), replacing `build/BuildDocs.cfc` and `commandbox-docbox`. Snapshot docs publish to `contentbox/<version>-snapshot`
-   The login screen has a "Keep me signed in" checkbox. Administrators turn it on or off and set how many days it lasts (default 14)
-   The username is no longer stored in a cookie to fill the login form
-   Everyone who used "remember me" or a trusted device signs in once more after upgrading

### Removed

-   The Mango Blog and MachBlog importers

### Fixed

-   [CONTENTBOX-1621](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1621) - The media manager image editor works again: the `bx-image` module is now installed and the editor loads the picture from the media route. Existing installations must add the module
-   [CONTENTBOX-1617](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1617) - Security: public `/__media/` requests could read files outside the media folder. Paths are now validated, only the `contentbox` disk and the media disks of your sites can be named, and refused or missing files answer a real `404`
-   [CONTENTBOX-1616](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1616) - API logins follow the login blocker: after too many wrong passwords `/cbapi/v1/login` answers `429`, and the API and admin share the same attempt counts
-   [CONTENTBOX-1615](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1615) - The dashboard latest edits and latest drafts widgets and the My Profile page no longer fail with `Cannot sort by [contentVersions.createdDate]`
-   [CONTENTBOX-1611](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1611) - Deleting a user who belongs to a permission group no longer fails, and a user no longer cascades deletes to their permission groups
-   [CONTENTBOX-1610](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1610) - Submitted data can no longer change access fields on your own profile, approve an anonymous comment or set record flags. New comments through the REST API are linked to their content and wait for moderation
-   [CONTENTBOX-1612](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1612) - Failed admin logins are stored with their username and client IP again, so the login blocker blocks after `cb_security_max_attempts` wrong passwords
-   [CONTENTBOX-1609](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1609) - The client IP read from proxy headers is only used when it is a real IP address, and the comment moderation and login log screens encode the IPs, emails and usernames they show
-   The REST API (swagger) docs are published again with the API docs: the release workflow looked for them in the wrong test results folder
-   [CONTENTBOX-1602](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1602) - PostgreSQL: `DB_GRAMMAR=PostgresLowercaseGrammar@contentbox-cli` (the grammar ships with contentbox-cli, and `contentbox install` writes it) so the migrations create lowercase names the ORM can find. The migrations now stop with a clear message on PostgreSQL when no lowercase grammar is set, instead of silently creating mixed-case names
-   [CONTENTBOX-1603](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1603) - The admin subscribers page no longer fails on PostgreSQL: the comment subscription grouping selects the content key and title only and loads the content entities separately

## [6.3.7] - 2026-12-30

### Fixed

-   [CONTENTBOX-1606](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1606) - Security hardening of the two factor enrollment actions
-   [CONTENTBOX-1607](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1607) - Security hardening of password reset tokens and two factor codes
-   Admin requests from signed out visitors no longer fail with cbsecurity 3.10+
-   [CONTENTBOX-1608](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1608) - Admin import, export, permission group changes and global password resets now require `TOOLS_IMPORT`, `TOOLS_EXPORT`, `PERMISSIONS_ADMIN` or `AUTHOR_ADMIN`. Editors no longer have access by default

## [6.3.6] - 2026-12-30

### Security

-   [CONTENTBOX-1617](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1617) - Public `/__media/` requests could read files outside the media folder. Paths are now validated, only the `contentbox` disk and the media disks of your sites can be named, and refused or missing files answer a real `404`

## [6.3.5] - 2026-12-23

### Fixed

-   API and JWT logins no longer create a persistent HTML admin session. Only the HTML login flow, after its password-reset and two-factor gates, persists a login

## [6.3.4] - 2026-11-20

### Fixed

-   [CONTENTBOX-1573](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1573) - Chunked bulk deletes in LoginTrackerService to avoid "Too many parameters were provided in this RPC request" errors

## [6.3.3] - 2026-09-18

## [6.3.2] - 2025-12-05

### Fixed

-   Fixed an issue where different engines were handing defaults

## [6.3.1] - 2025-10-20

## [6.3.0] - 2025-10-03

## [6.1.1] - 2025-03-19

## [6.1.0] - 2025-03-18

## [6.0.5] - 2024-04-23

### Fixed

-   CONTENTBOX-1510 - Emails being sanitized and invalidated on Comment form submission

## [6.0.4] - 2024-02-20

### Fixed

-   JS Library Patches
-   [CONTENTBOX-1509](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1509) `featuredImage` URL on initial migration should be nullable

## [6.0.3] - 2024-02-13

### Updated

-   All github actions

### Bugs

-   [CONTENTBOX-1507](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1507) BulkSave not accounting for sites when filtering and saving
-   [CONTENTBOX-1506](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1506) Updated all server.jsons to use \`env\` for the ortus orm extension since the latest lucee build broken extensions via jvm args
-   [CONTENTBOX-1505](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1505) RenderView widget exception when using \`view()\` to render the view

## [6.0.2] - 2024-01-15

### Bugs

-   [CONTENTBOX-1501](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1501) Init migration needs to verify permissions and roles separately to make sure it passes on created dbs

## [6.0.1] - 2023-12-20

### Bugs

-   [CONTENTBOX-1500](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1500) Defensive coding for permissions migration on new instance

## [6.0.0] - 2023-12-18

### Bugs

-   [CONTENTBOX-1323](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1323) Import With Overwrite Throws an Error
-   [CONTENTBOX-1370](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1370) UI Disappoints in Menu Manager and Broken ContentMenuItem Functionality
-   [CONTENTBOX-1404](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1404) Issue Importing Site using ContentBox 5.03 and a fresh export
-   [CONTENTBOX-1406](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1406) Switching Editors Sends Item Being Edited in to Draft Status
-   [CONTENTBOX-1427](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1427) CBRequest postRender of AdminBar will throw errors if Buffer is flushed to Browser
-   [CONTENTBOX-1428](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1428) Incorrect Site and Parent Re-Assignment When Using Admin Bar Edit
-   [CONTENTBOX-1439](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1439) NOW for a new blog post doesn't update the time anymore with the alpine updates
-   [CONTENTBOX-1445](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1445) Menu Manager Create new does not working
-   [CONTENTBOX-1450](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1450) menu manager sandbox display is broken
-   [CONTENTBOX-1453](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1453) modules_user is not currently included in the ormSettings so some contentbox modules on forgebox don't work without Application.cfc being updated by the user
-   [CONTENTBOX-1454](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1454) files fail to upload in media manager after server restart
-   [CONTENTBOX-1462](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1462) Generated Sitemap has broken links
-   [CONTENTBOX-1467](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1467) FeedGenerator.cfc Incompatible with ACF 2018+
-   [CONTENTBOX-1468](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1468) getOpenGraphMeta broken for description
-   [CONTENTBOX-1472](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1472) Ensure visibility of Menu Toggle in mobile views
-   [CONTENTBOX-1476](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1476) Links do not have enough contrast
-   [CONTENTBOX-1481](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1481) Missing Icons
-   [CONTENTBOX-1482](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1482) PageInclude/EntryInclude/Menu widgets are not including the current site
-   [CONTENTBOX-1484](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1484) Menu Preview Error
-   [CONTENTBOX-1496](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1496) checkAll failing due to window scoping issues
-   [CONTENTBOX-1498](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1498) Missing fieldset tag
-   [CONTENTBOX-1499](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1499) An error is recorded in the log when initialising a custom widget in an add-on module

### New Features

-   [CONTENTBOX-1270](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1270) ContentBox Content Templates
-   [CONTENTBOX-1377](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1377) Add Child Layout Property to Pages
-   [CONTENTBOX-1451](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1451) use onServerInstall migration scripts from latest CommandBox on server scripts
-   [CONTENTBOX-1477](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1477) Upgrade to ColdBox 7
-   [CONTENTBOX-1480](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1480) cfconfig definitions additions to the server definitions
-   [CONTENTBOX-1487](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1487) Ability to define domain aliases for sites for domain detection
-   [CONTENTBOX-1491](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1491) Migration to cfmigrations for full database and seeding creations instead of ORM
-   [CONTENTBOX-1492](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1492) Added the cors module to the site since we have API deployments now
-   [CONTENTBOX-1497](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1497) New Content Editing Focus mode to remove distractions
-   [CONTENTBOX-1452](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1452) Convert File Operations to cbfs

### Improvements

-   [CONTENTBOX-721](https://ortussolutions.atlassian.net/browse/CONTENTBOX-721) Menu Manager Improvements
-   [CONTENTBOX-1296](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1296) Add historical slug storage and automatic redirects
-   [CONTENTBOX-1399](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1399) Editors Should Have the Ability to Evict Content Cache with new permission: RELOAD_CACHES
-   [CONTENTBOX-1429](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1429) Sitemap Search in Admin is extremely slow on large sites.
-   [CONTENTBOX-1447](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1447) Logical Groupings for Content Template Form Fields
-   [CONTENTBOX-1448](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1448) Move Global Content Template Assignment Up to Template List
-   [CONTENTBOX-1455](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1455) 'Remove All' button is displayed under Blog > Custom Fields even when there are no custom fields defined.
-   [CONTENTBOX-1458](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1458) Remove content returnformats for pdf to avoid server and bot attacks
-   [CONTENTBOX-1469](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1469) Improve position of the menu toggle
-   [CONTENTBOX-1474](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1474) Enhance logo quality
-   [CONTENTBOX-1488](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1488) latest logins should only be displayed if the tracker is enabled
-   [CONTENTBOX-1489](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1489) SEO for meta data on home page, needs to follow site rules instead of page only rules
-   [CONTENTBOX-1490](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1490) Removed moment js to luxon for increased support and viability
-   [CONTENTBOX-1494](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1494) When using hierarchical slugs on the contentstore and pages the api does not work for retreiveing the right slug due to CF decoding of encoded slugs

### Tasks

-   [CONTENTBOX-1172](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1172) Migrate UI development from bower/grunt to npm/elixir
-   [CONTENTBOX-1321](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1321) Convert from Yarn to NPM for package management
-   [CONTENTBOX-1470](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1470) Update Panels Styles
-   [CONTENTBOX-1471](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1471) Update Tabs Styles
-   [CONTENTBOX-1473](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1473) Update Sidebar Styles
-   [CONTENTBOX-1478](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1478) Remove old tuckey urlrewrite.xml as this is now in the CommandBox Core
-   [CONTENTBOX-1493](https://ortussolutions.atlassian.net/browse/CONTENTBOX-1493) ContentBox Express removed since we now have CommandBox

[Unreleased]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.3.7...HEAD

[6.3.7]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.3.6...v6.3.7

[6.3.6]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.3.5...v6.3.6

[6.3.5]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.3.4...v6.3.5

[6.3.4]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.3.3...v6.3.4

[6.3.3]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.3.2...v6.3.3

[6.3.2]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.3.1...v6.3.2

[6.3.1]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.3.0...v6.3.1

[6.3.0]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.1.1...v6.3.0

[6.1.1]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.1.0...v6.1.1

[6.1.0]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.0.5...v6.1.0

[6.0.5]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.0.4...v6.0.5

[6.0.4]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.0.3...v6.0.4

[6.0.3]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.0.2...v6.0.3

[6.0.2]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.0.1...v6.0.2

[6.0.1]: https://github.com/Ortus-Solutions/ContentBox/compare/v6.0.0...v6.0.1

[6.0.0]: https://github.com/Ortus-Solutions/ContentBox/compare/71a6cf9852fa15afd7732da947c2738f9fc7d844...v6.0.0
