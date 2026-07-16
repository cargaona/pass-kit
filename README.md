# pass-kit-wayland

A rofi-driven, Wayland-native toolkit for [pass](https://www.passwordstore.org/)
(the standard unix password manager). It lets you copy, type, generate, capture,
and sync passwords and OTPs without touching the terminal.

Everything is exposed through a single dispatcher (`pk`) plus one
directly-bindable binary per action, so you can either pop a menu or bind each
action to its own key.

## Actions

| Action     | Binary        | What it does                                            |
| ---------- | ------------- | ------------------------------------------------------ |
| Copy       | `pk-copy`     | Select an entry, copy password (or OTP) to clipboard   |
| Type       | `pk-type`     | Autotype the password (or OTP) into the focused window |
| Generate   | `pk-generate` | Create a new entry with a generated password           |
| OTP        | `pk-otp`      | Copy the current OTP code for an entry                 |
| Sync       | `pk-sync`     | `pass git pull` / `push`                               |
| Remove     | `pk-remove`   | Delete an entry (with confirmation)                    |
| Move       | `pk-move`     | Move / rename an entry                                  |
| QR capture | `pk-qr`       | Screenshot an `otpauth://` QR code into pass-otp       |

Run `pk` with no argument for an interactive menu of all actions, or
`pk <action>` to jump straight to one.

## How secrets are delivered

- **Copy (default):** uses `pass -c`, so the clipboard auto-clears after
  `PASSWORD_STORE_CLIP_TIME` seconds (pass's default is 45).
- **Type:** types the secret into the focused window using `dotool` on Wayland
  (or `wtype` / `xdotool` depending on session and configuration).
- Entries containing an `otpauth://` URI are detected automatically and handled
  via `pass otp`.
- Non-ASCII secrets (e.g. containing `ñ`) are typed verbatim. If a character
  still mistypes on an unusual keyboard layout, set
  `PASS_KIT_TYPE_BACKEND=wtype` as a fallback.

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
| `PASS_KIT_ROFI_ARGS`       | (empty)              | Extra args appended to every rofi invocation  |
| `PASS_KIT_TYPE_BACKEND`    | `auto`               | Autotype backend: `dotool`, `wtype`, `xdotool`, or `auto` |

## Usage with Nix

Run directly without installing:

```sh
nix run .              # the dispatcher menu
nix run .#qr           # jump straight to QR capture
# or from a remote repo:
nix run github:<user>/qr-otp-generate
```

Build standalone executables (produces `./result/bin/pk*`):

```sh
nix build .
./result/bin/pk
```

Enter a dev shell with all runtime deps + `shellcheck`:

```sh
nix develop
```

## Launching

When installed via a module (below), the tools are available two ways:

- **On `PATH`** as `pk` and `pk-<action>` — usable from a terminal,
  compositor keybinds, or run-style launchers (`rofi -show run`).
- **As app entries** — `Pass Kit (Wayland)` and `Pass Kit (Wayland) — QR OTP Capture` `.desktop` files
  are installed, so they also appear in drun-style launchers (rofi, wofi, app
  grids).

Plain `nix run .` / `nix build .` do **not** put anything on `PATH`; use a module
(or `nix profile install`) for that.

## Keybinding

Bind whichever actions you use most. Examples:

Hyprland:

```
bind = SUPER, P, exec, pk
bind = SUPER SHIFT, P, exec, pk-type
bind = SUPER, O, exec, pk-otp
bind = SUPER SHIFT, O, exec, pk-qr
```

Sway:

```
bindsym $mod+p exec pk
bindsym $mod+Shift+p exec pk-type
bindsym $mod+o exec pk-otp
bindsym $mod+Shift+o exec pk-qr
```

## NixOS module

```nix
{
  inputs.pass-kit-wayland.url = "github:<user>/qr-otp-generate";

  # in your system configuration:
  imports = [ inputs.pass-kit-wayland.nixosModules.default ];
  programs.pass-kit-wayland.enable = true;
}
```

## Home Manager module

```nix
{
  inputs.pass-kit-wayland.url = "github:<user>/qr-otp-generate";

  # in your home configuration:
  imports = [ inputs.pass-kit-wayland.homeManagerModules.default ];
  programs.pass-kit-wayland.enable = true;
}
```

### Options

- `programs.pass-kit-wayland.enable` — install the toolkit.
- `programs.pass-kit-wayland.installRuntimeDeps` (default `true`) — also install the
  runtime dependencies user/system-wide so they're available interactively. The
  wrapped binaries work regardless; set to `false` to keep them out of your
  ambient environment.
- `programs.pass-kit-wayland.package` — override the package.
