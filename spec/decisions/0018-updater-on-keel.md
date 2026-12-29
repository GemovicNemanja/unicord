# 0018 — Update through Keel's signed-tag updater with Unicord's release keys

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

A Developer ID app (record 0009) updates itself or not at all. The owner's distribution decision of 2026-12-16 named Sparkle, with its update feed on GitHub. On 2026-12-17 the owner replaced it with an updater of the owner's own design: no feed and no framework, only signed git tags and release archives on GitHub. The owner's code-sharing decisions of the same day put that updater into Keel, as `KeelUpdater` and the scripts of Keel's `tooling/update`.

The update check is the one network request the app makes (`AGENTS.md` §4), and it must send nothing about the Mac. An update replaces the whole bundle, and with it the CLI that agents' hosts run.

The alternatives were Sparkle, an appcast feed with EdDSA signatures and a framework in the bundle, or the signed-tag updater, which reuses the release tags and the mirror Unicord publishes anyway (record 0017).

## Decision

- **The updater is `KeelUpdater` with Keel's update scripts**, vendored through Keel's tooling and never edited here. There is no Sparkle and no update feed.
- **The check.** The app finds the newest `v<version>` tag on the public mirror with `git ls-remote`, verifies the tag's SSH signature against the release keys the app carries, downloads that tag's GitHub Release zip, checks it against the SHA-256 named in the signed tag and against its `.sha256` file, and installs only a build that the installed app's Developer ID requirement and Gatekeeper accept. The check sends nothing about the Mac.
- **Release keys.** The app carries its allowed signers: the key the release step signs with and a backup kept offline, so losing one strands no installed copy. Rotating a key is a release, signed by a key still trusted, whose list names the new one. No private half of a key is ever in the repository.
- **What Unicord supplies:** its product file, `unicord.keel.json`, naming the app, its identifiers, the mirror, the releases, the tag trailers and the update hooks; the release keys; the health-check hook the swap runs before deciding whether the new version is installed or rolled back; the `app.check_for_updates` setting (install, tell the person, or never check); and what the app shows.
- **The swap** replaces the whole bundle, so the CLI updates with the app. A running `unicord mcp` keeps the old binary until its host restarts it.
- **Gate.** The updater, its release keys and any Keel bump that changes `KeelUpdater`, the login item or the vendored release and update scripts are under the Distribution gate.

## Consequences

- **Buys:** no feed to host or sign separately; one artifact per release serves both the mirror and updates; about 150 lines of Unicord code instead of a framework, with the check, verification and scripts in Keel.
- **Costs:** Unicord has no helper process whose answer proves a new version works, so it designs its own health-check hook; what that hook checks is recorded by the `release-pipeline` spike, which also checks that a swap keeps the login item, the widgets and the App Group's widget snapshots. The updater depends on GitHub serving the mirror's tags and releases. A host's running MCP server lags the app after an update until the host restarts it.
- **Unverified:** the update scripts are proven on an installed copy only by a release-to-release update, and the updater work records how Unicord's first one went. The check runs `git ls-remote`; on a Mac without the command line developer tools `/usr/bin/git` is a stub that offers to install them, so the release walk's run on such a Mac (`PLAN.md` §12.7) shows how the check behaves there.
- **Forecloses:** Sparkle, delta updates and an update feed.
- **Plan and spec changes:** none. `PLAN.md` §2.7 and §2.8 already describe this updater.
