# Contributing to Unicord

Thank you for wanting to help. Unicord is built by one person, in this repository.

## Issues and discussions are welcome

- **Found a bug?** [Open an issue](https://github.com/GemovicNemanja/unicord/issues/new/choose) with the bug report form. The Unicord and macOS versions, what you did and what happened are what make it fixable.
- **An idea, a question or a template to share?** Start a [discussion](https://github.com/GemovicNemanja/unicord/discussions).
- **Before you post anything,** take out what is private: your own entries and tracker names, names, email addresses, paths in your home folder, and output that shows other people's data. A small made-up data folder that shows the problem is best. Issues and discussions are public.
- **A security problem?** Report it privately, as [`SECURITY.md`](SECURITY.md) describes, and never in a public issue.

## Pull requests are not accepted

Code contributions aren't accepted, and a pull request from outside is closed without a review. The pull requests here are the maintainer's own, so you can follow the work as it happens. If code helps explain a bug or an idea, fork the repository and link your branch from the issue or discussion. It is read on GitHub, never checked out, built or run, so say in words what it shows.

## Building from source

Build it yourself to read the code at work, check a bug against a change, or run your own copy.

### What you need

- **A Mac with Apple silicon and macOS 26.**
- **Xcode** with the macOS 26 SDK, the full app, not only the Command Line Tools: the app builds with `xcodebuild`.
- **A clone of the repository**, not a ZIP download: the build number counts the commits.
- **A network connection** for the first build, which downloads the one Swift package dependency, [Keel](https://github.com/GemovicNemanja/keel), at the version `Package.resolved` pins.

```sh
make setup   # once per clone: copies the git hooks into the clone
make check   # conventions, the private check, formatting, warnings and every test
make build   # the Swift package, the `unicord` command line included
make app     # the app, unsigned, into apps/macos/build, with the command line inside
make help    # every target
```

On Linux the package holds only the pure modules, which read the format and compute values, and `make check` runs their tests.

### Run your own copy

`make app-signed` builds the app in Release and signs it with the identity `UC_SIGN_IDENTITY` names, the name `security find-identity -v -p codesigning` prints, such as an Apple Development certificate a free Apple Account makes in Xcode (Settings, Accounts, Manage Certificates):

```sh
UC_SIGN_IDENTITY="Apple Development: <you> (<id>)" make app-signed
```

It writes `apps/macos/build/Unicord.app`. Copy it to `/Applications` and open it. Start it with a data folder of its own while you try it, so your own files are never touched: `open apps/macos/build/Unicord.app --args -UnicordDataFolder <folder>`, and the command line inside takes `--data <folder>`.

[`PLAN.md`](PLAN.md) explains what Unicord is and how it is built, [`AGENTS.md`](AGENTS.md) the rules the work and the code are held to, and [`spec/`](spec/README.md) the contracts the code implements.

## Code of conduct

Be kind and assume good faith. Harassment, insults and personal attacks get a comment removed and its author blocked from the repository.
