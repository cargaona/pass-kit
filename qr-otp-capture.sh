#!/usr/bin/env bash
#
# qr-otp-capture.sh
#
# Screenshot a QR code containing an otpauth:// URI, then store it in your
# password-store via `pass otp`. Intended to be bound to a global keybinding.
#
# Bind this in your window manager / compositor to:
#   /home/char/projects/personal/code/qr-otp-generate/qr-otp-capture.sh
#
# Flow:
#   1. Drag-select the screen region with the QR code (slurp + grim).
#   2. Decode the otpauth:// URI (zbarimg).
#   3. Pick / type the target pass path, e.g. aws/client/otp-username (rofi).
#   4. Insert via `pass otp insert` (intermediate dirs auto-created).
#
# Requires: grim, slurp, zbarimg, rofi, pass (with pass-otp), notify-send.

set -euo pipefail

PASSWORD_STORE_DIR="${PASSWORD_STORE_DIR:-$HOME/.password-store}"

notify() {
	# $1 = message, $2 = urgency (optional: low|normal|critical)
	notify-send -u "${2:-normal}" "QR OTP" "$1" 2>/dev/null || true
}

# --- Temp file (holds the secret QR) — always cleaned up ---------------------
tmp="$(mktemp --suffix=.png)"
trap 'rm -f "$tmp"' EXIT

# --- 1. Select region & screenshot ------------------------------------------
geom="$(slurp 2>/dev/null || true)"
if [[ -z "$geom" ]]; then
	notify "Cancelled (no region selected)."
	exit 0
fi
grim -g "$geom" "$tmp"

# --- 2. Decode QR -----------------------------------------------------------
uri="$(zbarimg -q --raw "$tmp" 2>/dev/null || true)"
if [[ -z "$uri" ]]; then
	notify "No QR code found in the selected region." critical
	exit 1
fi
if [[ "$uri" != otpauth://* ]]; then
	notify "QR is not an otpauth:// OTP code." critical
	exit 1
fi

# --- 3. Choose target pass path ---------------------------------------------
# Seed rofi with existing entries; free text is still accepted for new paths.
suggestions="$(
	find "$PASSWORD_STORE_DIR" -type f -name '*.gpg' 2>/dev/null \
		| sed -e "s#^$PASSWORD_STORE_DIR/##" -e 's#\.gpg$##' \
		| sort
)"

path="$(
	printf '%s\n' "$suggestions" \
		| rofi -dmenu -i -p 'pass path' \
			-mesg 'Select or type a new path, e.g. aws/client/otp-username'
)"
path="${path#"${path%%[![:space:]]*}"}" # ltrim
path="${path%"${path##*[![:space:]]}"}" # rtrim
if [[ -z "$path" ]]; then
	notify "Cancelled (no path given)."
	exit 0
fi

# --- 4. Insert into the store -----------------------------------------------
if printf '%s\n' "$uri" | pass otp insert --force "$path" >/dev/null 2>&1; then
	notify "Saved OTP: $path"
else
	notify "Failed to save OTP: $path" critical
	exit 1
fi
