# Package-manager policy

Each executable has one preferred owner. Installing the same CLI through more
than one manager makes PATH order decide which version runs and makes updates
hard to reason about.

| What it is | Preferred owner | Notes |
|---|---|---|
| Runtimes and standalone developer CLIs | Mise | Node, Python, Bun, pnpm, uv, Ruff, gh, jq, ripgrep, fd, bat, fzf, zoxide, ShellCheck, shfmt, StyLua, RTK. Project configs can override global versions. |
| macOS apps, native tools, and system dependencies | Homebrew | Desktop apps, fonts, shell plugins, native libraries, services, and remaining Brewfile tools. Keep runtime packages when another formula requires them. |
| Remaining intentional JavaScript globals | npm or pnpm | Prefer Mise for published standalone CLIs; retain editable local packages and tools that require their package manager. Project dependencies stay local. |
| Vendor-managed CLIs | Vendor installer | Mise itself uses its official installer. Claude Code stays vendor-managed in this migration; its desktop cask is a separate app. |

On macOS and Linux, `install.sh` links the `mise/` directory to
`~/.config/mise` before installing tools. With package installation enabled,
`minimal` requests `gh` and `delta`. Intel Macs request `gh`, `rust` and
`cargo:git-delta` to build the delta executable. Both `development` and
`desktop` install the full set of tools declared for the host platform.

The update settings in [mise/config.toml](../mise/config.toml) apply separately.

- Mise checks for its own updates every three days and waits one day after release.
- Everyday CLIs with `auto_update = "24h"` use a three-day minimum release age.
- Build and package tools with `auto_update = false` require a manual upgrade.
- Global Node and Python versions are pinned exactly. Change the pins to take
  patch releases or use a project configuration to select a different version.

A vendor updater must not overwrite Mise's versioned installation. Keep a tool
vendor-owned until its updater is disabled or delegates to Mise correctly.

`uv/uv.toml` sets a three-day minimum age for package uploads during resolution.

`npm/npmrc` contains public defaults only. The installer copies it to `~/.npmrc`
on first install and preserves existing local configuration. It converts links
to the template into regular files with the same contents. To repair a dangling
link to the retired root `.npmrc`, it copies the template settings and keeps
npm's default global prefix so existing global installs stay accessible to npm.
Private registry settings and login tokens belong in the local `~/.npmrc`.

New installs use `~/.npm-global` as the npm prefix and add its bin directory to
PATH. The pnpm global bin comes from `pnpm bin --global` and is expected at
`~/Library/pnpm/bin` on a standard macOS setup.

## Commands

```bash
package-sync             # verify npm and pnpm global-store setup
package-sync --update    # update global npm and pnpm packages
package-sync --npm       # check only npm
package-sync --update --pnpm

mise outdated --global  # inspect available global tool upgrades
mise upgrade --global   # update within configured requests
update-everything        # updates mise tools and remaining npm/pnpm globals
brew-sync                # permits policy-owned tools outside Homebrew
doctor                   # reports PATH or installer-policy issues
```

`brew-sync` consults `bin/lib/package-policy.sh`. When a listed formula or
cask is absent but the preferred external command is available, it reports the
tool as healthy instead of asking Homebrew to install a duplicate. Add a record
there before moving a tool between package managers.

`RUN_MISE_UPGRADE=false` in `~/.config/good-morning/config` disables the Mise
step in `update-everything`; npm/pnpm retain their existing independent switches.
The Mise step uses `--global` even when invoked from a project.

During migration, install and verify the Mise executable before removing its
Homebrew copy. Check `brew uses --installed <formula>` first; keep required
formulae and never use `--ignore-dependencies`. `brew-sync --add` and `--update`
exclude policy-supplied tools rather than restoring duplicate declarations.
Keep npm/pnpm PATH support while any intentional globals still need it.
