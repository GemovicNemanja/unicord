<h1 align="center">Unicord</h1>

<p align="center">
  <b>Track anything in plain Markdown files, from your menu bar.</b><br>
  Your agents set up trackers and log entries over MCP. You log and review in the menu bar.<br>
  Your folder of files stays the only source of truth.
</p>

<p align="center">
  <a href="LICENSE.md"><img src="https://img.shields.io/badge/license-Apache--2.0-2ea44f?style=flat" alt="License: Apache-2.0"></a>
  <a href="#install"><img src="https://img.shields.io/badge/macOS-26%20on%20Apple%20silicon-0a84ff?style=flat&logo=apple&logoColor=white" alt="macOS 26 on Apple silicon"></a>
  <a href="spec/mcp/README.md"><img src="https://img.shields.io/badge/works%20with-Claude%20Code%20%7C%20Codex-7c3aed?style=flat" alt="Works with Claude Code and Codex"></a>
  <a href="#features"><img src="https://img.shields.io/badge/log%20from-menu%20bar%20%7C%20CLI%20%7C%20MCP-e8590c?style=flat" alt="Log from the menu bar, the command line and MCP"></a>
</p>

<p align="center">
  <a href="CONTRIBUTING.md#building-from-source"><img src="https://img.shields.io/badge/Build%20from%20source-0f766e?style=for-the-badge&logo=data:image/svg%2bxml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHdpZHRoPSIxNiIgaGVpZ2h0PSIxNiIgdmlld0JveD0iMCAwIDE2IDE2IiBmaWxsPSJub25lIj4KICA8cGF0aCBkPSJNMyAxMS41VjguNUMzIDguMjIzODYgMy4yMjM4NiA4IDMuNSA4QzMuNzc2MTQgOCA0IDguMjIzODYgNCA4LjVWMTEuNUM0IDExLjc3NjEgNC4yMjM4NiAxMiA0LjUgMTJIMTEuNUMxMS43NzYxIDEyIDEyIDExLjc3NjEgMTIgMTEuNVY4LjVDMTIgOC4yMjM4NiAxMi4yMjM5IDggMTIuNSA4QzEyLjc3NjEgOCAxMyA4LjIyMzg2IDEzIDguNVYxMS41QzEzIDEyLjMyODQgMTIuMzI4NCAxMyAxMS41IDEzSDQuNUMzLjY3MTU3IDEzIDMgMTIuMzI4NCAzIDExLjVaTTcuNSAzLjVDNy41IDMuMjIzODYgNy43MjM4NiAzIDggM0M4LjI3NjE0IDMgOC41IDMuMjIzODYgOC41IDMuNVY4LjI5Mjk3TDkuNjQ2NDggNy4xNDY0OEM5Ljg0MTc1IDYuOTUxMjIgMTAuMTU4MyA2Ljk1MTIyIDEwLjM1MzUgNy4xNDY0OEMxMC41NDg4IDcuMzQxNzUgMTAuNTQ4OCA3LjY1ODI1IDEwLjM1MzUgNy44NTM1Mkw4LjM1MzUyIDkuODUzNTJDOC4xNTgyNSAxMC4wNDg4IDcuODQxNzUgMTAuMDQ4OCA3LjY0NjQ4IDkuODUzNTJMNS42NDY0OCA3Ljg1MzUyQzUuNDUxMjIgNy42NTgyNSA1LjQ1MTIyIDcuMzQxNzUgNS42NDY0OCA3LjE0NjQ4QzUuODQxNzUgNi45NTEyMiA2LjE1ODI1IDYuOTUxMjIgNi4zNTM1MiA3LjE0NjQ4TDcuNSA4LjI5Mjk3VjMuNVoiIGZpbGw9IiNmZmZmZmYiLz4KPC9zdmc+Cg==" alt="Build from source"></a>
  <a href="PLAN.md"><img src="https://img.shields.io/badge/Plan-2563eb?style=for-the-badge&logo=data:image/svg%2bxml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHdpZHRoPSIxNiIgaGVpZ2h0PSIxNiIgdmlld0JveD0iMCAwIDE2IDE2IiBmaWxsPSJub25lIj4KICA8cGF0aCBkPSJNNyAxMS41VjguNUg2LjVDNS42NzE1NyA4LjUgNSA3LjgyODQzIDUgN1Y0SDMuNUMzLjIyMzg2IDQgMyAzLjc3NjE0IDMgMy41QzMgMy4yMjM4NiAzLjIyMzg2IDMgMy41IDNIMTIuNUMxMi43NzYxIDMgMTMgMy4yMjM4NiAxMyAzLjVDMTMgMy43NzYxNCAxMi43NzYxIDQgMTIuNSA0SDZWN0M2IDcuMjc2MTQgNi4yMjM4NiA3LjUgNi41IDcuNUgxMi41QzEyLjc3NjEgNy41IDEzIDcuNzIzODYgMTMgOEMxMyA4LjI3NjE0IDEyLjc3NjEgOC41IDEyLjUgOC41SDhWMTEuNUM4IDExLjc3NjEgOC4yMjM4NiAxMiA4LjUgMTJIMTIuNUMxMi43NzYxIDEyIDEzIDEyLjIyMzkgMTMgMTIuNUMxMyAxMi43NzYxIDEyLjc3NjEgMTMgMTIuNSAxM0g4LjVDNy42NzE1NyAxMyA3IDEyLjMyODQgNyAxMS41WiIgZmlsbD0iI2ZmZmZmZiIvPgo8L3N2Zz4K" alt="Plan"></a>
  <a href="spec/README.md"><img src="https://img.shields.io/badge/Specifications-4f46e5?style=for-the-badge&logo=data:image/svg%2bxml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHdpZHRoPSIxNiIgaGVpZ2h0PSIxNiIgdmlld0JveD0iMCAwIDE2IDE2IiBmaWxsPSJub25lIj4KICA8cGF0aCBkPSJNMTEuNSAzLjVDMTEuNSAzLjIyMzg2IDExLjI3NjEgMyAxMSAzSDYuNDAwMzlDNS45NzIxIDMgNS42ODAxMiAzLjAwMDE3IDUuNDU1MDggMy4wMTg1NUM1LjIzNjE1IDMuMDM2NDcgNS4xMjQwNSAzLjA2OTU2IDUuMDQ1OSAzLjEwOTM4QzQuODU3OTMgMy4yMDUyMSA0LjcwNTIxIDMuMzU3OTMgNC42MDkzOCAzLjU0NTlDNC41Njk1NiAzLjYyNDA1IDQuNTM2NDcgMy43MzYxNSA0LjUxODU1IDMuOTU1MDhDNC41MDAxNyA0LjE4MDEyIDQuNSA0LjQ3MjEgNC41IDQuOTAwMzlWOS41MDI5M0M0LjkxODA5IDkuMTg4NDEgNS40MzY1MyA5IDYgOUgxMUMxMS4yNzYxIDkgMTEuNSA4Ljc3NjE0IDExLjUgOC41VjMuNVpNMTEgMTFDMTEuMjc2MSAxMSAxMS41IDExLjIyMzkgMTEuNSAxMS41QzExLjUgMTEuNzc2MSAxMS4yNzYxIDEyIDExIDEySDZDNS43MjM4NiAxMiA1LjUgMTEuNzc2MSA1LjUgMTEuNUM1LjUgMTEuMjIzOSA1LjcyMzg2IDExIDYgMTFIMTFaTTkuNSA0QzkuNzc2MTQgNCAxMCA0LjIyMzg2IDEwIDQuNUMxMCA0Ljc3NjE0IDkuNzc2MTQgNSA5LjUgNUg2LjVDNi4yMjM4NiA1IDYgNC43NzYxNCA2IDQuNUM2IDQuMjIzODYgNi4yMjM4NiA0IDYuNSA0SDkuNVpNMTIuNSA4LjVDMTIuNSA5LjMyODQzIDExLjgyODQgMTAgMTEgMTBINkM1LjE3MTU3IDEwIDQuNSAxMC42NzE2IDQuNSAxMS41QzQuNSAxMi4zMjg0IDUuMTcxNTcgMTMgNiAxM0gxMkMxMi4yNzYxIDEzIDEyLjUgMTMuMjIzOSAxMi41IDEzLjVDMTIuNSAxMy43NzYxIDEyLjI3NjEgMTQgMTIgMTRINkM0LjYxOTI5IDE0IDMuNSAxMi44ODA3IDMuNSAxMS41VjQuOTAwMzlDMy41IDQuNDg4NiAzLjQ5OTk4IDQuMTQ5MjQgMy41MjI0NiAzLjg3NDAyQzMuNTQ1NDMgMy41OTMwMSAzLjU5NDE0IDMuMzM0NDQgMy43MTc3NyAzLjA5MThDMy45MDk1MSAyLjcxNTU0IDQuMjE1NTQgMi40MDk1MSA0LjU5MTggMi4yMTc3N0M0LjgzNDQ0IDIuMDk0MTQgNS4wOTMwMSAyLjA0NTQzIDUuMzc0MDIgMi4wMjI0NkM1LjY0OTI0IDEuOTk5OTggNS45ODg2IDIgNi40MDAzOSAySDExQzExLjgyODQgMiAxMi41IDIuNjcxNTcgMTIuNSAzLjVWOC41WiIgZmlsbD0iI2ZmZmZmZiIvPgo8L3N2Zz4K" alt="Specifications"></a>
  <a href="spec/decisions/README.md"><img src="https://img.shields.io/badge/Decisions-7c3aed?style=for-the-badge&logo=data:image/svg%2bxml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHdpZHRoPSIxNiIgaGVpZ2h0PSIxNiIgdmlld0JveD0iMCAwIDE2IDE2IiBmaWxsPSJub25lIj4KICA8cGF0aCBkPSJNMTMgOEMxMyA1LjIzODU4IDEwLjc2MTQgMyA4IDNDNS4yMzg1OCAzIDMgNS4yMzg1OCAzIDhDMyAxMC43NjE0IDUuMjM4NTggMTMgOCAxM0MxMC43NjE0IDEzIDEzIDEwLjc2MTQgMTMgOFpNMTQgOEMxNCAxMS4zMTM3IDExLjMxMzcgMTQgOCAxNEM0LjY4NjI5IDE0IDIgMTEuMzEzNyAyIDhDMiA0LjY4NjI5IDQuNjg2MjkgMiA4IDJDMTEuMzEzNyAyIDE0IDQuNjg2MjkgMTQgOFogTTcuNSA1QzcuNSA0LjcyMzg2IDcuNzIzODYgNC41IDggNC41QzguMjc2MTQgNC41IDguNSA0LjcyMzg2IDguNSA1VjcuNzkyOTdMOS44NTM1MiA5LjE0NjQ4QzEwLjA0ODggOS4zNDE3NSAxMC4wNDg4IDkuNjU4MjUgOS44NTM1MiA5Ljg1MzUyQzkuNjU4MjUgMTAuMDQ4OCA5LjM0MTc1IDEwLjA0ODggOS4xNDY0OCA5Ljg1MzUyTDcuNjQ2NDggOC4zNTM1MkM3LjU1MjcyIDguMjU5NzUgNy41IDguMTMyNjEgNy41IDhWNVoiIGZpbGw9IiNmZmZmZmYiLz4KPC9zdmc+Cg==" alt="Decisions"></a>
</p>
<p align="center">
  <a href="https://wonder.design"><img src="https://img.shields.io/badge/Designed%20in%20Wonder-1e1b4b?style=for-the-badge&logo=data:image/svg%2bxml;base64,PHN2ZyB3aWR0aD0iNjQwIiBoZWlnaHQ9IjY0MCIgdmlld0JveD0iMTkyIDE5MiA2NDAgNjQwIiBmaWxsPSJub25lIiB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHhtbG5zOnhsaW5rPSJodHRwOi8vd3d3LnczLm9yZy8xOTk5L3hsaW5rIj4KPHVzZSB4bGluazpocmVmPSIjc3Ryb2tlMF80Mjk0XzUxIiBmaWxsPSJ1cmwoI3BhaW50MF9saW5lYXJfNDI5NF81MSkiLz4KPHVzZSB4bGluazpocmVmPSIjc3Ryb2tlMF80Mjk0XzUxIiBmaWxsPSJ3aGl0ZSIgZmlsbC1vcGFjaXR5PSIwLjEiLz4KPGRlZnM+CjxsaW5lYXJHcmFkaWVudCBpZD0icGFpbnQwX2xpbmVhcl80Mjk0XzUxIiB4MT0iMTExMC42MiIgeTE9IjEyOS44MTkiIHgyPSI4NjkuNTI0IiB5Mj0iOTk4LjAwNyIgZ3JhZGllbnRVbml0cz0idXNlclNwYWNlT25Vc2UiPgo8c3RvcCBzdG9wLWNvbG9yPSIjRTlEQkQ1Ii8+CjxzdG9wIG9mZnNldD0iMC4xMjUiIHN0b3AtY29sb3I9IiNFRUQ0Q0IiLz4KPHN0b3Agb2Zmc2V0PSIwLjI1IiBzdG9wLWNvbG9yPSIjRUVEMkM4Ii8+CjxzdG9wIG9mZnNldD0iMC4zNzUiIHN0b3AtY29sb3I9IiNFRkNBQzgiLz4KPHN0b3Agb2Zmc2V0PSIwLjQ0MzcxIiBzdG9wLWNvbG9yPSIjRjNDMkNDIi8+CjxzdG9wIG9mZnNldD0iMC42MDA3ODMiIHN0b3AtY29sb3I9IiNGNEEwQ0MiLz4KPHN0b3Agb2Zmc2V0PSIwLjc1IiBzdG9wLWNvbG9yPSIjREI3REM3Ii8+CjxzdG9wIG9mZnNldD0iMC44NzUiIHN0b3AtY29sb3I9IiM4MThGRDciLz4KPHN0b3Agb2Zmc2V0PSIxIiBzdG9wLWNvbG9yPSIjNTY5NUQ5Ii8+CjwvbGluZWFyR3JhZGllbnQ+CjxwYXRoIGlkPSJzdHJva2UwXzQyOTRfNTEiIGQ9Ik03MDguMDU4IDIyMy4zMDJDNzQzLjk0NCAyMjAuNzM4IDc3Ny43OTYgMjM0LjQ3NyA3OTYuNjY2IDI2NS43MjlDODE4LjkwMiAzMDIuNTU3IDgwNC4xNzQgMzQ4LjcyNCA3ODguNjYgMzg4Ljg0OUw3NjcuNDQzIDQ0My43MjNDNzQ4LjczMyA1MDEuNTMyIDc0OC43MzMgNTYzLjc3MiA3NjcuNDQzIDYyMS41ODFMNzcxLjE1MSA2MzMuMDQ1Qzc4OS4wNjYgNjg4LjQgNzY4LjM5NyA3NDguOTQzIDcyMC4zNjkgNzgxLjc4NEM2ODMuNjMgODA2LjkwNiA2MzUuMzg4IDgwNy40NzIgNTk4LjA2OCA3ODMuMjIyQzU3Mi4xNDMgNzY2LjM3NSA1NDUuNTE3IDc0Ni43MDcgNTE0LjYyNyA3NDUuMzg1QzUxNC4wOTIgNzQ1LjM2MiA1MTMuNTU2IDc0NS4zNDYgNTEzLjAyIDc0NS4zMzZMNTExLjUgNzQ1LjMxNkM1MTAuNDY0IDc0NS4zMjIgNTA5LjQyNiA3NDUuMzUzIDUwOC4zOTEgNzQ1LjQwNkM0NzcuNTEzIDc0Ni45ODggNDUwLjg1NiA3NjYuMzc1IDQyNC45MzIgNzgzLjIyMkMzODcuNjEyIDgwNy40NzIgMzM5LjM2OSA4MDYuOTA2IDMwMi42MzEgNzgxLjc4NEMyNTQuNjAzIDc0OC45NDMgMjMzLjkzMiA2ODguMzk5IDI1MS44NDYgNjMzLjA0NUwyNTUuNTU3IDYyMS41ODFDMjc0LjI2NyA1NjMuNzcyIDI3NC4yNjcgNTAxLjUzMiAyNTUuNTU3IDQ0My43MjNMMjM0LjM0IDM4OC44NDlDMjE4LjgyNiAzNDguNzI0IDIwNC4wOTggMzAyLjU1NyAyMjYuMzM0IDI2NS43MjlDMjQ1LjIwNCAyMzQuNDc4IDI3OS4wNTMgMjIwLjczOSAzMTQuOTM5IDIyMy4zMDJDMzUxLjU3NyAyMjUuOTE5IDM4Mi44MjggMjU5Ljc4NyA0MDAuMDYgMjg2LjU4N0w0MDEuMTE0IDI4Ny45NzlDNDA4LjM5NCAyOTcuNTgyIDQyMi44ODkgMjk3LjQwNSA0MjkuOTMxIDI4Ny42MjZDNDQ3LjA2MyAyNjEuMTgzIDQ3Ny43MDcgMjQyLjMwMSA1MTEuNSAyNDIuMDM5TDUxMy4wODIgMjQyLjA2NEM1NDYuMjE4IDI0Mi44NTMgNTc2LjIwNSAyNjEuNTk3IDU5My4wNjkgMjg3LjYyNkM2MDAuMTExIDI5Ny40MDYgNjE0LjYwNiAyOTcuNTgzIDYyMS44ODYgMjg3Ljk3OUw2MjIuOTQgMjg2LjU4N0M2NDAuMTcyIDI1OS43ODcgNjcxLjQyMSAyMjUuOTE5IDcwOC4wNTggMjIzLjMwMlpNNDMxLjAwMyA0MDkuOTE5QzQwOC4yMTYgNDA5LjkxOSAzODkuNzQyIDQ0NC40MzkgMzg5Ljc0MiA0ODcuMDI0QzM4OS43NDIgNTI5LjYxIDQwOC4yMTYgNTY0LjEzMyA0MzEuMDAzIDU2NC4xMzNDNDUzLjc5MSA1NjQuMTMzIDQ3Mi4yNjUgNTI5LjYxIDQ3Mi4yNjUgNDg3LjAyNEM0NzIuMjY1IDQ0NC40MzkgNDUzLjc5MSA0MDkuOTE5IDQzMS4wMDMgNDA5LjkxOVpNNTkxLjk5MSA0MDkuOTE5QzU2OS4yMDQgNDA5LjkyIDU1MC43MzIgNDQ0LjQ0IDU1MC43MzIgNDg3LjAyNEM1NTAuNzMyIDUyOS42MDkgNTY5LjIwNCA1NjQuMTMyIDU5MS45OTEgNTY0LjEzM0M2MTQuNzc5IDU2NC4xMzMgNjMzLjI1MyA1MjkuNjEgNjMzLjI1MyA0ODcuMDI0QzYzMy4yNTMgNDQ0LjQzOSA2MTQuNzc5IDQwOS45MTkgNTkxLjk5MSA0MDkuOTE5WiIvPgo8L2RlZnM+Cjwvc3ZnPgo=" alt="Designed in Wonder"></a>
  <a href="https://x.com/NemanjaGemovic"><img src="https://img.shields.io/badge/Creator%20on%20X-000000?style=for-the-badge&logo=x&logoColor=white" alt="Creator on X: @NemanjaGemovic"></a>
  <a href="https://www.linkedin.com/in/nemanja-gemovic"><img src="https://img.shields.io/badge/Creator%20on%20LinkedIn-0a66c2?style=for-the-badge&logo=data:image/svg%2bxml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI+PHBhdGggZmlsbD0iI2ZmZmZmZiIgZD0iTTIwLjQ1IDIwLjQ1aC0zLjU2di01LjU3YzAtMS4zMy0uMDItMy4wNC0xLjg1LTMuMDQtMS44NSAwLTIuMTQgMS40NS0yLjE0IDIuOTR2NS42N0g5LjM1VjloMy40MXYxLjU2aC4wNWMuNDgtLjkgMS42NC0xLjg1IDMuMzctMS44NSAzLjYgMCA0LjI3IDIuMzcgNC4yNyA1LjQ2djYuMjh6TTUuMzQgNy40M2EyLjA2IDIuMDYgMCAxIDEgMC00LjEzIDIuMDYgMi4wNiAwIDAgMSAwIDQuMTN6TTcuMTIgMjAuNDVIMy41NlY5aDMuNTZ2MTEuNDV6Ii8+PC9zdmc+" alt="Creator on LinkedIn"></a>
</p>

## Quick start

Unicord has no published release yet, so you build it from a clone. It needs a Mac with Apple silicon, macOS 26 and Xcode.

```sh
git clone https://github.com/GemovicNemanja/unicord.git
cd unicord
make setup && make app
open apps/macos/build/Unicord.app --args -UnicordDataFolder ~/unicord-try
```

1. **Open Unicord** with a folder of its own, as above, so your own files are never touched while you try it.
2. **Pick a template** in the Templates window. Answer a few questions, watch the live preview, and it becomes a tracker file in your folder.
3. **Connect your agent.** Claude Code, Codex or another MCP host starts `Unicord.app/Contents/Helpers/unicord mcp` and can then list your trackers, log entries and set up new ones from templates.

## How it works

1. **A tracker is a file.** It names its fields, the formulas over them and its goals, in the format [`spec/format/`](spec/format/README.md) specifies. A day's entries are lines under that day's heading, one line each.
2. **An agent or you write it.** Every write goes through one path that locks the file, checks it hasn't changed since it was read, validates the result and replaces it in one step. A hand edit in any editor is read and checked like any other change.
3. **Unicord shows it.** The menu bar shows today's value and goal for each tracker, and the dashboards you set up, with every number computed from the files. A day without an entry is missing, never zero.

## Features

- **Your files, complete without the app.** Plain Markdown in `~/Unicord` by default, readable and editable in any editor, and versioned with git if you like. A file Unicord can't read stays as you wrote it and is shown with what's wrong.
- **Track anything.** Nothing domain-specific is built in: every tracker defines its own fields, formulas, goals and schedule, daily, every few days or by a rule.
- **Templates.** Built-in templates in four packs, health, body, habits and vitals, set up water, sleep, mood, medication, a daily habit and more in a few questions ([`templates/`](templates/README.md)). Templates are plain files too.
- **The menu bar panel.** Today's trackers and your dashboards' charts, light and dark: goals, limits, streaks, trends and records, with missing days shown as missing.
- **The command line.** `unicord` inside the app: `list`, `today`, `log`, `templates`, `use` and `mcp`, each with `--data <folder>` and `--json` for scripts ([`spec/mcp/cli.md`](spec/mcp/cli.md)).
- **MCP tools for agents.** `tracker_list`, `today`, `entry_record`, `template_list` and `template_use` ([`spec/mcp/`](spec/mcp/README.md)).
- **One settings file.** Your settings live in `unicord.yaml` in your folder. A broken settings file is reported, and the last settings that worked stay in force.
- **Private by design.** No account, no server, no telemetry. Unicord makes no network request and calls no model.

## Install

Unicord has no published release. It needs a Mac with Apple silicon and macOS 26. [`CONTRIBUTING.md`](CONTRIBUTING.md#building-from-source) has every step to build it, sign your own copy and run it with a data folder of its own.

## Documentation

- [`PLAN.md`](PLAN.md): what Unicord is, how it is built and why, and the tickets that build it.
- [`spec/`](spec/README.md): the contracts the code implements, with conformance fixtures.
- [`spec/decisions/`](spec/decisions/README.md): the decision record behind each seam.
- [`AGENTS.md`](AGENTS.md): the rules the work is done by, and the principles and standards the code is held to.

## FAQ

**Is Unicord open source?** Yes. It is licensed under the [Apache License 2.0](LICENSE.md): you may use, copy, modify and share it for any purpose, under the license's terms.

**Does Unicord send my data anywhere?** No. Your files stay in your folder, and Unicord has no account, no server and no telemetry.

**Can I edit the files myself?** Yes. Every file is plain Markdown with a published format. Unicord reads a hand edit and checks it, and a file it can't read stays as you wrote it.

**What happens if I stop using Unicord?** Nothing changes in your files. They are complete without the app, in a format with a published specification.

## Contributing

Bug reports, ideas and questions are welcome in [issues](https://github.com/GemovicNemanja/unicord/issues) and [discussions](https://github.com/GemovicNemanja/unicord/discussions). Pull requests are not accepted; [`CONTRIBUTING.md`](CONTRIBUTING.md) explains why, and how to build Unicord from source if you want to. Report security problems privately, as [`SECURITY.md`](SECURITY.md) describes.

## Credits

Unicord was designed in [Wonder](https://wonder.design), and its icons are [Wonder Icons](https://wonder.design/icons) ([source](https://github.com/aquila-lab/wonder-icons), MIT), through [Keel](https://github.com/GemovicNemanja/keel), the author's shared Swift packages, which also hold its design system. Its type is [Inter](https://rsms.me/inter/). [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) lists every work Unicord carries and its license.

## License

Unicord is © 2026 Nemanja Gemovic, licensed under the [Apache License, Version 2.0](LICENSE.md), with its notice in [`NOTICE`](NOTICE). Third-party components keep their own licenses, listed in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

---

<p align="center">
  Made by Nemanja Gemovic · <a href="https://x.com/NemanjaGemovic">X @NemanjaGemovic</a> · <a href="https://github.com/GemovicNemanja">GitHub @GemovicNemanja</a>
</p>
