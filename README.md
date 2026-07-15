# qr-otp-capture

Screenshot a QR code containing an `otpauth://` URI, decode it, and store it in
your [password-store](https://www.passwordstore.org/) via `pass otp`. Intended to
be bound to a global keybinding in a Wayland compositor.

## Flow

1. Drag-select the screen region with the QR code (`slurp` + `grim`).
2. Decode the `otpauth://` URI (`zbarimg`).
3. Pick / type the target pass path, e.g. `aws/client/otp-username` (`rofi`).
4. Insert via `pass otp insert` (intermediate dirs auto-created).

## Requirements

Wayland only. Runtime dependencies (`grim`, `slurp`, `zbar`, `rofi`, `pass` with
`pass-otp`, `libnotify`) are bundled automatically when run through Nix — the
wrapped binary puts them on its own `PATH`.

## Usage with Nix

Run directly without installing:

```sh
nix run .
# or, from a remote repo:
nix run github:<user>/qr-otp-generate
```

Build a standalone executable (produces `./result/bin/qr-otp-capture`):

```sh
nix build .
./result/bin/qr-otp-capture
```

Enter a dev shell with all runtime deps + `shellcheck`:

```sh
nix develop
```

## Launching

When installed via one of the modules below, the tool is available two ways:

- **On `PATH`** as `qr-otp-capture` — works from a terminal, a compositor
  keybind, or run-style launchers (`rofi -show run`, `rofi -show drun`).
- **As an app entry** — a `.desktop` file (`QR OTP Capture`) is installed, so it
  also shows up in graphical / drun-style launchers (rofi, wofi, app grids).

Note: plain `nix run .` / `nix build .` do **not** put anything on `PATH`; use a
module (or `nix profile install`) for that.

## Keybinding

Bind the installed binary in your compositor. Get its store path with
`nix build . && readlink -f result/bin/qr-otp-capture`, or reference the binary
installed by the module (`qr-otp-capture`).

Example (Hyprland):

```
bind = SUPER, O, exec, qr-otp-capture
```

Example (Sway):

```
bindsym $mod+o exec qr-otp-capture
```

## NixOS module

```nix
{
  inputs.qr-otp-generate.url = "github:<user>/qr-otp-generate";

  # in your system configuration:
  imports = [ inputs.qr-otp-generate.nixosModules.default ];
  programs.qr-otp-capture.enable = true;
}
```

## Home Manager module

```nix
{
  inputs.qr-otp-generate.url = "github:<user>/qr-otp-generate";

  # in your home configuration:
  imports = [ inputs.qr-otp-generate.homeManagerModules.default ];
  programs.qr-otp-capture.enable = true;
}
```

### Options

- `programs.qr-otp-capture.enable` — install the tool.
- `programs.qr-otp-capture.installRuntimeDeps` (default `true`) — also install
  the runtime dependencies user/system-wide so they're available interactively.
  The wrapped binary works regardless; set to `false` to keep them out of your
  ambient environment.
- `programs.qr-otp-capture.package` — override the package.
