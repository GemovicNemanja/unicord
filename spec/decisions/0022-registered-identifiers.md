# 0022 — Fix the identifiers as registered, signed with the owner's Developer ID certificate

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Four identifiers can never change after the first signed build without stranding the person's state: the bundle ID names the Application Support folder that holds the journal, the index and the backups, and the change notification every writer posts; the App Group names the container that holds the widget snapshots; the system ties placed widgets to the widget extension's identifier; the iCloud container is reserved for the iPhone phase (`PLAN.md` §2.3, §2.5, §2.8). Record 0009 left them to their own record, written before the first signed build.

The owner's identity decision of 2026-12-16 chose the names in the `dev.<product>.app` pattern, so that no domain is needed, and asked that they be registered in the developer account first, with a variant only if a name was taken. The owner's distribution decision of 2026-12-17 reports the registration: every name was free and is registered exactly as chosen, and the owner's Developer ID Application certificate signs Unicord.

## Decision

- **The identifiers**, as registered in the owner's developer account:

  | Identifier | Value | Registered as |
  |---|---|---|
  | Bundle ID | `dev.unicord.app` | App ID "Unicord", with the App Groups and iCloud capabilities |
  | Widget extension | `dev.unicord.app.widgets` | App ID "Unicord Widgets", with the App Groups capability |
  | App Group | `group.dev.unicord.app` | Attached to both App IDs |
  | iCloud container | `iCloud.dev.unicord.app` | Attached to the app's App ID; reserved for the iPhone phase, unused by v1 |

- **No variant was taken.** The values are the ones `PLAN.md` §2.8 lists, so the plan and the specs that use them need no change.
- **The helper CLI has no App ID.** It is signed inside the app's bundle at `Contents/Helpers/unicord`, without the App Group (record 0003).
- **Signing.** The owner's Developer ID Application certificate signs the app, the CLI and the widget extension. The certificate and its private key stay on the owner's Mac; no certificate, private key, password or keychain export is ever committed, and CI builds unsigned (record 0009).
- **Provisioning profiles** are not part of this record. They come with the signing work: the `release-pipeline` spike, then the release pipeline it informs. Which entitlements each target claims, and when the app claims the iCloud container, are decided there under the Distribution gate.
- **The App Group profile question.** The `widget-logging` spike checks, on a notarized build, whether the widget extension, and the app that writes the snapshots, need a provisioning profile that names `group.dev.unicord.app` to use the group container without a prompt (record 0014). Its record states the answer, and the signing work follows it.
- **Further identifiers.** If the `controls` spike shows that controls need their own extension, its identifier is registered then and fixed by a new record; none of the four above changes.
- **Gate.** Any change to these identifiers, the signing certificate, provisioning or entitlements is under the Distribution gate (record 0009).

## Consequences

- **Buys:** code, specs and entitlements can name every identifier now, with no placeholder to replace before the first signed build.
- **Costs:** the names are permanent: renaming any of them after the first signed build strands the Application Support folder, the widget snapshots and placed widgets on every installed copy.
- **Unverified here:** that the registered identifiers sign, notarize and use the group container without a prompt. The `widget-logging` and `release-pipeline` spikes prove that on a notarized build; if either needs a different identifier, its record supersedes this one.
- **Forecloses:** a variant name without a new record.
- **Plan and spec changes:** none.
