---
name: contentbox-security
description: Use this skill when touching authentication, permissions, admin or API handlers, settings, redirects, public endpoints or anything that returns user data in ContentBox core.
---

# ContentBox core security rules

## Admin permissions live in code

- Two core firewall rules (`static.CORE_RULES` in `modules/contentbox/ModuleConfig.cfc`) guard the admin and
  the file browser. They run ahead of every other rule.
- Every admin handler or action declares its permission: `function save( event, rc, prc ) secured="AUTHOR_ADMIN"`.
- Do not add database security rules for core pages.

## New admin or API action checklist

1. `secured` with the narrowest permission
2. A spec proving a user without it is refused
3. Reads are guarded too, not only writes

## Submitted data

- Entities declare `this.population = { include : [], exclude : [] }`. Keep IDs, record flags, permissions and
  moderation fields out of `include`.
- Set those explicitly in the handler. Only trusted code passes `ignoreTargetLists = true`.

## Output

- Encode anything a visitor typed, including emails, IPs and usernames on admin screens.
- Think about what a response exposes when the caller chooses `includes`: related entities serialize their
  own default fields.

## Settings

- Secrets are listed in `SettingService` (`static.SECRET_SETTINGS`, `static.PROTECTED_SETTINGS`). Add new
  secret keys there. Use `isSecretSetting()` and `redactSecrets()` before showing or exporting settings.

## Login and sessions

- `securityService.login()` is request scoped unless `persistSession` is true.
- "Remember me" and trusted devices are server side records (`RememberTokenService`). Never put identity in a cookie.
- Redirect targets from input go through `securityService.isSafeRedirect()`.
- API logins share the login blocker with the admin.

## Disclosure

The repository is public. Do not describe an unfixed weakness in issues, comments, commit messages or docs.
Report it privately (see `.github/SECURITY.md`) and describe it in the pull request that fixes it.
