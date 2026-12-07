# herdr-notify

macOS notifications for [herdr](https://herdr.dev) agents that tell you which conversation needs
you, not just that an agent finished.

```
claude needs input
herdr-notify · ~/Projects/herdr-notify (master)
Add click-to-focus
```

- Agent and event (`finished` / `needs input`), space, directory, Git branch and the conversation
  title, for agents that put it in the terminal title (Claude Code does).
- Click to focus the agent's pane, even in another space or tab.
- Silent while the agent's tab is on screen and the terminal is the frontmost app.
- One notification per pane, removed once out of date (the agent resumes, the pane is focused, or
  the pane exits or closes).
- No burst of notifications from panes restored after a server restart.

A single Bash script, no build step.

## Requirements

macOS, herdr 0.9.5+, `jq` and `terminal-notifier`:

```sh
brew install jq terminal-notifier
```

## Install

```sh
herdr plugin install golman/herdr-notify
```

Update with `herdr plugin update golman/herdr-notify`.

Turn off herdr's own notifications to avoid duplicates (`~/.config/herdr/config.toml`):

```toml
[ui.toast]
delivery = "off"
```

macOS asks once to allow notifications from terminal-notifier. Click activates the terminal of the
attached herdr client (the newest one if several), or else the terminal herdr's server was started
from; to always bring forward a particular app, set `HERDR_NOTIFY_TERMINAL` to its bundle id.

## License

[MIT](LICENSE)
