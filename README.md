# shellhub

**Persistent named command sessions on tmux — with a status dashboard.**

Run long-lived commands (servers, builds, watchers, loops) in named tmux sessions that
survive terminal close and SSH disconnects — then check their status, tail their output,
and reattach from any machine, without digging through `tmux ls` / `tmux attach` boilerplate.

## Why

`tmux` already solves persistence, but raw tmux is awkward for scripting and monitoring:

- You have to remember session names and juggle `tmux ls` / `capture-pane` / `attach` by hand.
- There is no single place that answers "what is running right now, and what did it last print?"
- Automating tmux (from scripts or AI agents) trips over quoting and target-resolution bugs
  (see [Pitfalls](#pitfalls-why-shellhub-exists)).

shellhub is a thin bash wrapper (~200 lines) that adds named sessions, a status dashboard,
and output tailing on top of tmux — nothing else.

**The AI-agent angle (the problem this was built to solve).** When an AI agent drives your
machine through a plain terminal tool, its work is invisible: you can't see what it started,
and it can't easily watch a long-running command either. shellhub closes that loop — the
agent starts every long-lived command as `shellhub run <name> -- ...` and verifies it with
`shellhub logs <name>`, while you can run `shellhub ls` at any moment to see every session
the agent has open, tail its output without attaching, and jump in live with `shellhub
attach <name>`. The named sessions become a shared, human-readable trail of exactly what
the agent is running on your machine.

## Requirements

- `bash` (4.0+)
- `tmux` (tested on 3.8a)

## Install

```bash
git clone https://github.com/A1M918/shellhub.git
cd shellhub
./install.sh             # copy to ~/bin
# or, for development (edits in the repo apply instantly):
./install.sh --link
```

`install.sh` supports `--dry-run` (preview before executing) and `--bin DIR` (custom
install directory). Make sure the install directory is on your `PATH`.

## Usage

| Command | Purpose |
|---|---|
| `shellhub run <name> -- <cmd...>` | Start `cmd` in a named detached session |
| `shellhub run <name> --dry-run -- <cmd...>` | Preview the tmux invocation without running it |
| `shellhub ls` (aka `ps`, `status`) | Dashboard: state / PID / attached / uptime / last output line |
| `shellhub logs <name> [-n N]` (aka `log`, `tail`) | Last N lines of output (default 20) — without attaching |
| `shellhub attach <name>` | Live attach (detach: `Ctrl-b d`) |
| `shellhub kill <name>` | Stop session + command |
| `shellhub clean` | Remove sessions whose command has exited |
| `shellhub help` | Help |

### Example

```console
$ shellhub run time-loop -- bash -c 'while true; do date "+%F %T"; sleep 1; done'
started session 'time-loop'  (shellhub ls / logs time-loop / attach time-loop / kill time-loop)

$ shellhub ls
NAME             STATE    PID      ATT  UPTIME    LAST-OUTPUT
time-loop        running  789777   -    00:00:10  2026-12-13 21:48:35

$ shellhub logs time-loop -n 3
2026-12-13 21:48:33
2026-12-13 21:48:34
2026-12-13 21:48:35
```

Sessions keep running after you close the terminal. From another machine over SSH:

```bash
shellhub ls                 # see what is alive
shellhub attach time-loop   # watch it live
```

### Conventions that pay off

- **Descriptive names**: use kebab-case names that say what the session is (`dev-server`,
  `fw-build`, `time-loop`) — `shellhub ls` is only as useful as its names.
- **Reuse, don't duplicate**: check `shellhub ls` before starting a session for something
  that may already be running.
- **Verify starts**: after `run`, check `shellhub logs <name>` a few seconds later —
  output must be advancing. A session can read `running` while the command inside has
  actually died (the pane is just sitting at a shell prompt).

## How it works

- `run` creates a detached tmux session, enables `remain-on-exit` on its pane (so the
  output of a finished command stays visible), and types the command in.
- `ls` reads `tmux list-panes` format fields and `capture-pane`s the last non-empty line
  of each session's first pane.
- State is derived from `#{pane_dead}`: dead pane → `exited` (output preserved),
  live pane → `running`.
- All actions are appended to `~/.local/state/shellhub/shellhub.log`
  (override the directory with `SHELLHUB_LOG_DIR`).

## Pitfalls (why shellhub exists)

Raw tmux automation has sharp edges; shellhub works around three that bit us in practice:

1. **`tmux -F` emits literal `\t`, not tabs.** Format strings like
   `#{session_name}\t#{pane_pid}` produce a literal backslash-t, so tab-splitting
   silently fails. shellhub uses space-separated fields and puts the free-text field
   (the session name) *last*, so `read a b c name` absorbs spaces inside names.
2. **Numeric session names are ambiguous as targets.** `tmux ... -t 0` can resolve to
   another session's window instead of the session named `0`. shellhub resolves names to
   pane IDs (`%2`) via `list-panes` and always targets the pane ID.
3. **`send-keys` types literal text.** Passing `bash -c 'while true; do ...; done'`
   through `"$*"` loses the quoting; the pane's shell then chokes on `;`
   (`zsh: parse error near 'do'`) while the session still reads `running`. shellhub
   re-quotes every argv element with `printf '%q '`.
4. **Dead panes report an empty `pane_pid`.** A format string that includes it
   produces a blank field, and field-splitting shifts every later value left —
   dead sessions silently vanish from listings. shellhub keeps `pane_pid` out of
   the format string and queries it per live pane.

If you script tmux yourself, these are the bugs to watch for.

## License

MIT — see [LICENSE](LICENSE).