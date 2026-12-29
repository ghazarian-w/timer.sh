# timer

Counts down your entertainment allowance while anything distracting is
running. It has to be recharged manually.

Everything — daemon, panel status, count editing, app launching — is the
single self-contained `timer` script. There is no `SharedFunctions`, no
sibling helper files, and nothing to set up in your environment: copy the
one file onto your `PATH` and it works.

## Install

```sh
cp timer ~/bin/timer   # or anywhere else on your PATH
chmod +x timer
```

Stop any old `timer.sh` daemon first — it uses different state files and a
different locking scheme.

## Usage

```
timer [run] [-n|--no-close]   Run the daemon. -n: at time-up, warn once and
                              idle instead of closing apps / prompting.
timer status                  One line for a panel (see below).
timer toggle-console          Start/stop counting an external console.
timer stop | restart          Stop / restart the daemon.
timer add-hours [N]           Add N hours to the reserve (prompts if omitted).
timer add-seconds [N]         Add N seconds to the reserve (prompts if omitted).
timer transfer                Move the temporary counter into the reserve.
timer aside                   Move count + temp + reserve into the reserve, zero the rest.
timer penalty-hours N         Subtract N hours from the reserve (the ultimatum).
timer subtract [H M ...]      Subtract H:M entries from the reserve.
timer launch                  Restart the configured video sorter (edit `launcher=` in timer).
timer help                    Full help.
```

Legacy `ModifyCounts.sh` flags still work: `-t` (transfer), `-a` (aside),
`-h` (add-hours), `-s` (add-seconds), `-10` / `-100` (penalty-hours 10/100),
`-m` (subtract). Legacy `timer.sh` flags: `-c` (toggle-console), `-n` (run -n).

Modify commands stop the daemon, edit the counts, and restart it only if it
was running — so they never surprise-start a daemon you didn't ask for.
The numeric forms (`timer add-hours 2`) work without any dialog, which also
makes them scriptable; without a number they prompt via zenity when available.

## XFCE panel (genmon)

Old command:

```sh
echo "$(timer-status) Time : $timeDisplayNicer"
```

New command — just this:

```
timer status
```

It prints e.g. `🎬 Time : 1234 (5)`: an emoji (`🔴` daemon off, `🟡` daemon
on but nothing counted recently, `🎮` console, `🎬` mplayer/mpv, `▶️`
YouTube, `🟢` anything else), then the seconds left in the current block
and the reserve in whole hours in parentheses — the same figures the old
`$timeDisplayNicer` showed, but always fresh instead of frozen at shell startup.

## How charging works

One tick (1 second by default) is charged **once**, if anything distracting
is active: a visible, audible tracked window (mGBA, YouTube, mplayer,
MangaYouKnow, Steam, Prism Launcher, Mangayomi — edit `tracked_apps=` in
the script), a playing mpv (via its `/tmp/mpvsocket` IPC), a playing
mplayer process, or the external-console flag (`timer toggle-console`).

It doesn't matter which app a given second is blamed on — detection stops
at the first match, so overlapping detectors (mplayer's window *and* its
process, say) can no longer bill the same second twice. You only live each
second once.

When the current block empties, an hour is taken from the reserve. When both
are empty the app is closed, you're asked how many hours to recharge, and
the daemon exits if you cancel.

## State

Nothing is read from your environment. Defaults (overridable with
`TIMER_STATE_DIR` / `TIMER_RUNTIME_DIR`):

- `~/.local/share/timer/count`, `reservecount`, `tempcount`, `timers.log`
- `${XDG_RUNTIME_DIR:-/tmp}/timer/timer.pid`, `last_active`,
  `external_console_tracking.flag`

On first run, the old locations are migrated automatically if the new files
don't exist yet: `~/Ressources/count`, `~/bin/reservecount`,
`~/Ressources/timers.log`. Delete the originals once you've confirmed the
new ones look right.

`TIMER_TICK_SECONDS` (default `1`) and `TIMER_MPV_SOCKET` (default
`/tmp/mpvsocket`) are the only other knobs, and both have defaults.

## Dependencies

Bash, plus coreutils/util-linux basics (`flock`, `pgrep`/`pkill`). Optional
tools enable their detector/dialog and degrade gracefully without them:
`xdotool` (window matching/closing), `socat` + `jq` (mpv pause state),
`pactl` (sound check — a paused app is silent), `zenity` (dialogs; without
it, messages go to stdout/stderr and prompts are unavailable). X11 assumed
when window matching is used.
