#!/usr/bin/env bash
#
# common.sh — shared core for the pass-kit-wayland rofi front-end.
#
# Sourced by every pk subcommand. Provides password-store enumeration,
# rofi helpers, notifications, and secret delivery (clipboard / autotype).
#
# Configuration (all optional, env-var driven):
#   PASSWORD_STORE_DIR        Location of the store (default ~/.password-store).
#   PASSWORD_STORE_CLIP_TIME  Seconds before `pass -c` clears the clipboard.
#   PASS_KIT_ROFI_ARGS        Extra args appended to every rofi invocation.
#   PASS_KIT_TYPE_BACKEND     Autotype backend: dotool | xdotool | wtype | auto.

set -euo pipefail

PASSWORD_STORE_DIR="${PASSWORD_STORE_DIR:-$HOME/.password-store}"
export PASSWORD_STORE_DIR

# --- Notifications ----------------------------------------------------------
notify() {
	# $1 = message, $2 = urgency (optional: low|normal|critical)
	notify-send -u "${2:-normal}" "Pass Kit" "$1" 2>/dev/null || true
}

die() {
	notify "$1" critical
	exit 1
}

# --- Entry enumeration ------------------------------------------------------
# Prints one pass entry path per line (store-relative, no .gpg suffix), sorted.
list_entries() {
	find "$PASSWORD_STORE_DIR" -type f -name '*.gpg' 2>/dev/null \
		| sed -e "s#^$PASSWORD_STORE_DIR/##" -e 's#\.gpg$##' \
		| sort
}

# Prints existing directories in the store (for path suggestions), sorted.
list_dirs() {
	find "$PASSWORD_STORE_DIR" -type d -not -path '*/.git*' 2>/dev/null \
		| sed -e "s#^$PASSWORD_STORE_DIR##" -e 's#^/##' \
		| sed '/^$/d' \
		| sort
}

# --- rofi helpers -----------------------------------------------------------
# Read the toolkit's extra rofi args into an array (word-split intentionally).
_rofi_extra_args() {
	# shellcheck disable=SC2206
	local extra=(${PASS_KIT_ROFI_ARGS:-})
	printf '%s\n' "${extra[@]}"
}

# rofi_menu <prompt> [extra rofi args...] — stdin provides options, prints choice.
rofi_menu() {
	local prompt="$1"
	shift
	local extra=()
	mapfile -t extra < <(_rofi_extra_args)
	rofi -dmenu -i -p "$prompt" "${extra[@]}" "$@"
}

# rofi_confirm <prompt> — returns 0 if user picks "Yes".
rofi_confirm() {
	local prompt="$1" answer
	answer="$(printf 'No\nYes\n' | rofi_menu "$prompt")"
	[[ "$answer" == "Yes" ]]
}

# Select a single existing entry via rofi; prints the chosen path (may be empty).
select_entry() {
	local prompt="${1:-pass entry}"
	list_entries | rofi_menu "$prompt"
}

# --- Autotype backend detection --------------------------------------------
# Prints the autotype backend to use: dotool | xdotool | wtype.
detect_type_backend() {
	local backend="${PASS_KIT_TYPE_BACKEND:-auto}"
	if [[ "$backend" != "auto" ]]; then
		printf '%s\n' "$backend"
		return
	fi
	# Prefer dotool on Wayland; fall back to wtype, then xdotool.
	if [[ "${WAYLAND_DISPLAY:-}" != "" || "${XDG_SESSION_TYPE:-}" == "wayland" ]]; then
		if command -v dotool >/dev/null 2>&1; then
			printf 'dotool\n'
		elif command -v wtype >/dev/null 2>&1; then
			printf 'wtype\n'
		else
			printf 'dotool\n'
		fi
	else
		printf 'xdotool\n'
	fi
}

# type_text <text> — type a string into the focused window.
type_text() {
	local text="$1" backend
	backend="$(detect_type_backend)"
	case "$backend" in
	# dotool reads a newline-terminated `type <text>` command from stdin; the
	# trailing \n is required or the final (possibly multibyte, e.g. ñ)
	# character is dropped. Keep $text as a %s data arg so a literal % in the
	# secret is not misparsed as a printf conversion.
	dotool) printf 'type %s\n' "$text" | dotool ;;
	wtype) wtype -- "$text" ;;
	xdotool) printf '%s' "$text" | xdotool type --clearmodifiers --file - ;;
	*) die "Unknown type backend: $backend" ;;
	esac
}

# --- pass command dispatch --------------------------------------------------
# Some entries hold an otpauth:// URI rather than a password. Detect and return
# the correct pass subcommand ("show" or "otp") for a given entry.
pass_subcommand() {
	local entry="$1"
	if pass show "$entry" 2>/dev/null | grep -q '^otpauth://'; then
		printf 'otp\n'
	else
		printf 'show\n'
	fi
}

# --- Secret delivery --------------------------------------------------------
# deliver_secret <mode> <entry> — mode is "copy" or "type".
#   copy: uses `pass -c` so the clipboard auto-clears (respects clip time).
#   type: retrieves the first line and types it into the focused window.
deliver_secret() {
	local mode="$1" entry="$2" sub
	sub="$(pass_subcommand "$entry")"

	case "$mode" in
	copy)
		if [[ "$sub" == "otp" ]]; then
			pass otp code -c "$entry" >/dev/null 2>&1 \
				|| die "Failed to copy OTP: $entry"
			notify "Copied OTP (clears shortly): $entry"
		else
			pass show -c "$entry" >/dev/null 2>&1 \
				|| die "Failed to copy: $entry"
			notify "Copied password (clears shortly): $entry"
		fi
		;;
	type)
		local secret
		if [[ "$sub" == "otp" ]]; then
			secret="$(pass otp code "$entry" 2>/dev/null)"
		else
			secret="$(pass show "$entry" 2>/dev/null | head -n1)"
		fi
		[[ -n "$secret" ]] || die "Nothing to type for: $entry"
		type_text "$secret"
		;;
	*)
		die "Unknown delivery mode: $mode"
		;;
	esac
}
