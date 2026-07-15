# pass-toolkit

A rofi-driven, Wayland-native toolkit for [pass](https://www.passwordstore.org/)
(the standard unix password manager). It lets you copy, type, generate, capture,
and sync passwords and OTPs without touching the terminal.

Everything is exposed through a single dispatcher (`pass-menu`) plus one
directly-bindable binary per action, so you can either pop a menu or bind each
action to its own key.

## Actions

| Action     | Binary               | What it does                                             |
| ---------- | -------------------- | ------------------------------------------------------- |
| Copy       | `pass-menu-copy`     | Select an entry, copy password (or OTP) to clipboard    |
| Type       | `pass-menu-type`     | Autotype the password (or OTP) into the focused window  |
| Generate   | `pass-menu-generate` | Create a new entry with a generated password            |
| OTP        | `pass-menu-otp`      | Copy the current OTP code for an entry                  |
| Sync       | `pass-menu-sync`     | `pass git pull` / `push`                                |
| Remove     | `pass-menu-remove`   | Delete an entry (with confirmation)                     |
| Move       | `pass-menu-move`     | Move / rename an entry                                   |
| QR capture | `pass-menu-qr`       | Screenshot an `otpauth://` QR code into pass-otp        |

Run `pass-menu` with no argument for an interactive menu of all actions, or
`pass-menu <action>` to jump straight to one.

## How secrets are delivered

- **Copy (default):** uses `pass -c`, so the clipboard auto-clears after
  `PASSWORD_STORE_CLIP_TIME` seconds (pass's default is 45).
- **Type:** types the secret into the focused window using `dotool` on Wayland
  (or `wtype` / `xdotool` depending on session and configuration).
- Entries containing an `otpauth://` URI are detected automatically and handled
  via `pass otp`.

## Requirements

Wayland-first. GPG decryption is triggered when reading entries, and since these
tools are launched from rofi (no controlling terminal), **a graphical pinentry is
required**. The flake bundles `pinentry-gnome3`; make sure your `gpg-agent` uses
a GUI pinentry:

```
# ~/.gnupg/gpg-agent.conf
pinentry-program /run/current-system/sw/bin/pinentry-gnome3
```

All other runtime dependencies (`rofi`, `dotool`, `wtype`, `grim`, `slurp`,
`zbar`, `pass` with `pass-otp`, `libnotify`, `git`) are bundled automatically —
the wrapped binaries put them on their own `PATH`.

## Configuration

All configuration is via environment variables (no config file):

| Variable                   | Default              | Description                                   |
| -------------------------- | -------------------- | --------------------------------------------- |
| `PASSWORD_STORE_DIR`       | `~/.password-store`  | Location of the password store                |
| `PASSWORD_STORE_CLIP_TIME` | `45`                 | Seconds before the clipboard is cleared       |
| `PASS_MENU_ROFI_ARGS`      | (empty)              | Extra args appended to every rofi invocation  |
| `PASS_MENU_TYPE_BACKEND`   | `auto`               | Autotype backend: `dotool`, `wtype`, `xdotool`, or `auto` |

## Usage with Nix

Run directly without installing:

```sh
nix run .              # the dispatcher menu
nix run .#qr           # jump straight to QR capture
# or from a remote repo:
nix run github:<user>/qr-otp-generate
```

Build standalone executables (produces `./result/bin/pass-menu*`):

```sh
nix build .
./result/bin/pass-menu
```

Enter a dev shell with all runtime deps + `shellcheck`:

```sh
nix develop
```

## Launching

When installed via a module (below), the tools are available two ways:

- **On `PATH`** as `pass-menu` and `pass-menu-<action>` — usable from a terminal,
  compositor keybinds, or run-style launchers (`rofi -show run`).
- **As app entries** — `Pass Toolkit` and `Pass QR OTP Capture` `.desktop` files
  are installed, so they also appear in drun-style launchers (rofi, wofi, app
  grids).

Plain `nix run .` / `nix build .` do **not** put anything on `PATH`; use a module
(or `nix profile install`) for that.

## Keybinding

Bind whichever actions you use most. Examples:

Hyprland:

```
bind = SUPER, P, exec, pass-menu
bind = SUPER SHIFT, P, exec, pass-menu-type
bind = SUPER, O, exec, pass-menu-otp
bind = SUPER SHIFT, O, exec, pass-menu-qr
```

Sway:

```
bindsym $mod+p exec pass-menu
bindsym $mod+Shift+p exec pass-menu-type
bindsym $mod+o exec pass-menu-otp
bindsym $mod+Shift+o exec pass-menu-qr
```

## NixOS module

```nix
{
  inputs.pass-toolkit.url = "github:<user>/qr-otp-generate";

  # in your system configuration:
  imports = [ inputs.pass-toolkit.nixosModules.default ];
  programs.pass-toolkit.enable = true;
}
```

## Home Manager module

```nix
{
  inputs.pass-toolkit.url = "github:<user>/qr-otp-generate";

  # in your home configuration:
  imports = [ inputs.pass-toolkit.homeManagerModules.default ];
  programs.pass-toolkit.enable = true;
}
```

### Options

- `programs.pass-toolkit.enable` — install the toolkit.
- `programs.pass-toolkit.installRuntimeDeps` (default `true`) — also install the
  runtime dependencies user/system-wide so they're available interactively. The
  wrapped binaries work regardless; set to `false` to keep them out of your
  ambient environment.
- `programs.pass-toolkit.package` — override the package.
