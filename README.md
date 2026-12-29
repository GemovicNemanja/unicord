# Unicord

<p align="center">
  <a href="LICENSE.md"><img src="https://img.shields.io/badge/license-Apache--2.0-2ea44f?style=flat" alt="License: Apache-2.0"></a>
  <a href="#install"><img src="https://img.shields.io/badge/macOS-26%20on%20Apple%20silicon-0a84ff?style=flat&logo=apple&logoColor=white" alt="macOS 26 on Apple silicon"></a>
  <a href="spec/mcp/README.md"><img src="https://img.shields.io/badge/agents-MCP-7c3aed?style=flat" alt="Agents connect over MCP"></a>
</p>

Unicord is a macOS menu bar app that tracks anything. Its data is a folder of human-readable Markdown files, `~/Unicord` by default, and that folder is the only source of truth: any editor can read and change it, and it stays complete without the app. Your agents set up trackers, templates and dashboards and log entries over MCP; you log and review in the menu bar. Nothing domain-specific is built into the code: every tracker defines its own fields, and what a tracker for sleep, water or a habit looks like lives only in templates, which are plain files too.

## How it works

1. **A tracker is a file.** It names its fields, the formulas over them and its goals, in the format [`spec/format/`](spec/format/README.md) specifies. A day's entries are lines under that day's heading, one line each.
2. **An agent or you write it.** `unicord mcp` serves the Model Context Protocol, so Claude Code, Codex or another host can list your trackers, log an entry or create a tracker from a template. Every write goes through one path that locks the file, checks it hasn't changed since it was read, validates the result and replaces it in one step. A hand edit in any editor is read and checked like any other change.
3. **Unicord shows it.** The menu bar shows today's value and goal of each tracker and the dashboards you set up, each number computed from the files. A day without an entry is missing, never zero.

## Features

- **The menu bar panel**, with today's trackers and the dashboards' panels.
- **The Templates window**, where a template becomes a tracker after a few questions with a live preview. The built-in templates, in [`templates/`](templates/README.md), come in three packs: body, habits and health.
- **The command line**, `unicord`, inside the app: `list`, `today`, `log`, `templates`, `use` and `mcp`, each with `--data <folder>` for another data folder and `--json` for output a script can read ([`spec/mcp/cli.md`](spec/mcp/cli.md)).
- **MCP tools** for agents: `tracker_list`, `today`, `entry_record`, `template_list` and `template_use`. [`spec/mcp/`](spec/mcp/README.md) specifies the whole surface, and [`PLAN.md`](PLAN.md) §13 says which tickets build the rest.

Unicord makes no network request and calls no model.

## Install

Unicord has no published release. It needs a Mac with Apple silicon and macOS 26, and [`CONTRIBUTING.md`](CONTRIBUTING.md) says how to build it from source.

## Documentation

- [`PLAN.md`](PLAN.md): what Unicord is, how it is built and why, and the tickets that build it.
- [`spec/`](spec/README.md): the contracts the code implements, with conformance fixtures.
- [`spec/decisions/`](spec/decisions/README.md): the decision record behind each seam.
- [`AGENTS.md`](AGENTS.md): the rules the work is done by, and the principles and standards the code is held to.

## FAQ

**Is Unicord open source?** Yes. It is licensed under the [Apache License 2.0](LICENSE.md): you may use, copy, modify and share it for any purpose, under the license's terms.

**Does Unicord send my data anywhere?** No. Your files stay in your folder, and Unicord has no account, no server and no telemetry.

**Can I edit the files myself?** Yes. Every file is plain Markdown with a published format. Unicord reads a hand edit and checks it, and a file it can't read stays as you wrote it.

## Contributing

Bug reports, ideas and questions are welcome in [issues](https://github.com/GemovicNemanja/unicord/issues) and [discussions](https://github.com/GemovicNemanja/unicord/discussions). Pull requests are not accepted; [`CONTRIBUTING.md`](CONTRIBUTING.md) explains why, and how to build Unicord from source if you want to. Report security problems privately, as [`SECURITY.md`](SECURITY.md) describes.

## Credits

Unicord's type is [Inter](https://rsms.me/inter/), and its icons and design system come from [Keel](https://github.com/GemovicNemanja/keel), the author's shared Swift packages. [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) lists every work Unicord carries and its license.

## License

Unicord is © 2026 Nemanja Gemovic, licensed under the [Apache License, Version 2.0](LICENSE.md), with its notice in [`NOTICE`](NOTICE). Third-party components keep their own licenses, listed in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

---

<p align="center">
  Made by Nemanja Gemovic · <a href="https://x.com/NemanjaGemovic">X @NemanjaGemovic</a> · <a href="https://github.com/GemovicNemanja">GitHub @GemovicNemanja</a>
</p>
