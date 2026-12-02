#!/bin/bash
# Replaces herdr's own notifications (set [ui.toast] delivery = "off"): an agent that finished or waits
# for input gets a macOS notification with the conversation title, space, directory and branch.
# Like herdr: wait a moment and stay silent if the state changed meanwhile or the agent's tab is
# on screen (here: only while the terminal is also the frontmost app). Clicking the notification
# focuses that agent; it is removed once out of date (the agent works again, the pane is focused
# or closed).
set -euo pipefail

herdr=${HERDR_BIN_PATH:-herdr}
# The app to activate on click: the terminal herdr's server was started from.
terminal=${HERDR_NOTIFY_TERMINAL:-${__CFBundleIdentifier:-}}
event=${HERDR_PLUGIN_EVENT_JSON:-'{}'}
pane_id=$(jq -r '(.data // .).pane_id // empty' <<<"$event")
[[ -n $pane_id ]] || exit 0

state_dir=${HERDR_PLUGIN_STATE_DIR:-${TMPDIR:-/tmp}}/status
mkdir -p "$state_dir"
state=$state_dir/$pane_id
group="herdr-$pane_id"

clear_notification() {
	if [[ -e $state.sent ]]; then
		rm -f "$state.sent"
		terminal-notifier -remove "$group" >/dev/null || true
	fi
}

case ${HERDR_PLUGIN_EVENT:-} in
	pane.focused) clear_notification; exit 0 ;;
	pane.closed | pane.exited) clear_notification; rm -f "$state"; exit 0 ;;
esac

status=$(jq -r '(.data // .).agent_status // empty' <<<"$event")
[[ -n $status ]] || exit 0

# The event has no previous status, so remember each pane's last one. A pane seen for the first
# time (e.g. restored after a server restart) only seeds it, which keeps restores quiet.
previous=$(cat "$state" 2>/dev/null || true)
tmp=$state.$$
printf '%s\n' "$status" >"$tmp"
mv -f "$tmp" "$state"

case $status in
	done | idle) [[ $previous == working || $previous == blocked ]] && what="finished" ;;
	blocked) [[ -n $previous && $previous != blocked ]] && what="needs input" ;;
esac
if [[ -z ${what:-} ]]; then
	clear_notification
	exit 0
fi

sleep 1
pane=$("$herdr" pane get "$pane_id" | jq '.result.pane')
[[ $(jq -r '.agent_status' <<<"$pane") == "$status" ]] || exit 0

workspace=$("$herdr" workspace get "$(jq -r '.workspace_id' <<<"$pane")" | jq '.result.workspace')
front=$(lsappinfo info -only bundleid "$(lsappinfo front)" | sed -n 's/.*bundleID="\([^"]*\)".*/\1/p')
if [[ $front == "$terminal" && $(jq -r '.focused' <<<"$workspace") == true &&
	$(jq -r '.active_tab_id' <<<"$workspace") == $(jq -r '.tab_id' <<<"$pane") ]]; then
	exit 0
fi

agent=$(jq -r '.agent // "agent"' <<<"$pane")
conversation=$(jq -r '.terminal_title_stripped // ""' <<<"$pane")
cwd=$(jq -r '.foreground_cwd // .cwd // ""' <<<"$pane")
branch=$(git -C "$cwd" branch --show-current 2>/dev/null || true)
place="$(jq -r '.label' <<<"$workspace") · ${cwd/#$HOME/~}${branch:+ ($branch)}"

# terminal-notifier reads option values as property lists: a value that starts with a bracket or
# a quote is not decoded, so the notification is dropped without it. Escape the first character.
escape_leading() {
	case ${1:0:1} in
		'[' | '(' | '{' | '<' | '"') printf '\\%s' "$1" ;;
		*) printf '%s' "$1" ;;
	esac
}

# -execute runs through sh with a minimal PATH: use the absolute binary
herdr_bin=$(command -v "$herdr" 2>/dev/null || printf '%s' "$herdr")

# One notification per pane: a newer one replaces the previous
args=(
	-title "$(escape_leading "$agent $what")"
	-subtitle "$(escape_leading "$place")"
	-message "$(escape_leading "${conversation:-—}")"
	-group "$group"
	-execute "'$herdr_bin' agent focus '$pane_id'"
)
if [[ -n $terminal ]]; then
	args+=(-activate "$terminal")
fi
terminal-notifier "${args[@]}" >/dev/null
touch "$state.sent"
