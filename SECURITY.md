# Security policy

Unicord reads and writes a folder of your own files, lets agents act on it over MCP, and keeps some trackers away from them, so reports about what it guards are welcome and taken seriously.

## Reporting a vulnerability

Report it privately through GitHub: on the repository's **Security** tab, choose **Report a vulnerability**. Please don't open a public issue, discussion or pull request for it.

A useful report names the Unicord version (`unicord --version`), the macOS version, what you did, what happened and what you expected, with a made-up data folder rather than your own entries.

You'll get an acknowledgement within a week. A fix ships in the next release, and the advisory credits you unless you'd rather it didn't.

## What is in scope

Any way around what [`AGENTS.md`](AGENTS.md) §4 promises: a sensitive or hidden tracker whose content reaches an MCP result, a log, a widget or a notification; a change only you may allow that takes effect without you; a write that changes bytes it didn't target, or a file it replaced with something other than what was asked; text in an entry or a file that Unicord or its MCP server follows as an instruction; or a network request Unicord makes on its own.

## What is not

What an agent does with the access you gave it is up to that agent and its host. Unicord answers every call with the data the agent's access allows, and the data folder is as safe as the files and folders around it: anyone who can write to it can change what Unicord shows.

## Supported versions

Only the latest release receives fixes.
