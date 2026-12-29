# timer

Counts down your entertainment allowance while anything distracting is
running. It has to be recharged manually. One self-contained script — copy
it anywhere on your `PATH` and it works. `timer help` is the full manual.

The model is one balance of seconds, displayed as `HH:MM:SS`. It counts
down while you use a distracting app. At zero, normally, the stick arrives.
In negative mode it just keeps going down into debt instead (see below).

## Install

```sh
cp timer ~/bin/timer   # or anywhere else on your PATH
chmod +x timer
```

## Commands

```
timer [run] [--no-close]   Run the daemon. --no-close: at time-up, warn once
                           and idle at 0 instead of closing apps / prompting.
timer status               One line for a panel (see below).
timer negative [on|off]    Toggle negative mode (no argument = toggle).
                           The balance may go below zero with no enforcement.
                           Takes effect immediately, persists until switched off.
timer toggle-console       Start/stop counting an external console.
timer stop | restart       Stop / restart the daemon.
timer add-hours [N]        Add N hours to the balance (prompts if omitted).
                           Signed; adding to a negative balance pays off debt.
timer add-seconds [N]      Add N seconds to the balance (prompts if omitted).
timer penalty-hours N      Subtract N hours, in full. Any amount; a penalty
                           larger than the balance creates debt.
timer subtract [H M ...]   Subtract H:M entries, in full (prompts if no pairs).
timer help                 The full manual.
```

Modify commands stop the daemon, edit the balance, and restart it only if
it was running — so they never surprise-start a daemon you didn't ask for.
The numeric forms work without any dialog, which also makes them
scriptable; without a number they prompt via zenity when available.

## Negative mode

For spending entertainment you haven't earned — say, entertaining a guest.
Instead of inventing hours you don't have:

```sh
timer negative on     # guest arrives; the balance may go below zero
# ... time passes, the balance sinks: 00:10:00, 00:00:00, -00:05:00, -00:20:00
timer negative off    # enforcement is back at zero
```

No app gets closed and no recharge dialog ambushes you while negative mode
is on; the debt just accumulates in the balance. It's recorded honestly and
permanently, and the hours you earn later pay it off first: `timer
add-hours 1` against a balance of `-00:20:00` works debt off, it doesn't
grant a fresh hour to spend. Penalties work the same way: `timer
penalty-hours 2` against a balance of one hour leaves `-01:00:00` of debt
(operands are signed, so even `timer add-hours -1` does this). The panel
shows a `(negative)` marker while the mode is on so the state is never
invisible. The mode flag lives with the rest of the state (it survives
reboots) — flip it off when the guest leaves.

## XFCE panel (genmon)

Set the command to:

```
timer status
```

It prints e.g. `🎬 Time : 01:23:45`, or `🎮 Time : -00:12:03 (negative)` in
negative mode. (The output starts with a space so the emoji doesn't stick
to the panel edge.) The emoji: `🔴` daemon off, `🟡` daemon on but nothing
counted recently, `🎮` console, `🎬` mplayer/mpv, `▶️` YouTube, `🟢`
anything else.

## How counting works

One tick (1 second by default) is charged **once**, if anything distracting
is active: a visible, audible tracked window (mGBA, YouTube, mplayer,
mpv, MangaYouKnow, Steam, Prism Launcher, Mangayomi — edit `tracked_apps=`
in the script), a playing mplayer process, or the external-console flag
(`timer toggle-console`).

It doesn't matter which app a given second is blamed on — detection stops
at the first match, so overlapping detectors (mplayer's window *and* its
process, say) can no longer bill the same second twice. You only live each
second once.

YouTube is stricter than "window open + any sound": it counts only while a
video is actually playing. Pausing the video stops the counting
immediately — you don't have to switch tabs — and a paused tab with music
playing on the side charges nothing. Detection tries three tiers, because
browsers differ (Firefox, notably, publishes no media URL over MPRIS):

1. An MPRIS player (`playerctl`/`gdbus`) whose URL is YouTube, reporting
   Playing.
2. The browser's own MPRIS player status (the window title already matched
   YouTube, so that session's Playing/Paused is the video's state).
3. A RUNNING PulseAudio stream belonging to the browser window's process
   tree (`pactl list sink-inputs`).

Only if all three are unknown does it fall back to the
visible-window-plus-sound check. The browser window must still be visible.
(Tier 3 can't see a muted-but-playing video; tiers 1–2 can.)

mpv follows the same pattern: its IPC socket (the configured
`TIMER_MPV_SOCKET`, default `/tmp/mpvsocket`, or any `mpvsocket*` socket)
reports `pause` directly, and an mpv-mpris player does the same over MPRIS.
A definitive *paused* there suppresses the window fallback, so pausing mpv
while music plays elsewhere charges nothing. With no socket and no MPRIS,
mpv's own PulseAudio stream decides, then visible-window-plus-sound.

At zero (normal mode): the app is closed, you're asked how many hours to
recharge, and the daemon exits if you cancel. In negative mode: nothing,
the balance just keeps sinking.

## State — permanent, and never in /tmp

The balance is the thing you work to earn, so it lives in one permanent
directory, along with everything else timer-owned:

```
~/.local/share/timer/balance                 signed seconds (may go negative)
~/.local/share/timer/timers.log              every change, logged
~/.local/share/timer/daemon.log
~/.local/share/timer/timer.pid, .timer.lock  daemon bookkeeping
~/.local/share/timer/last_active             panel status input
~/.local/share/timer/external_console_tracking.flag
~/.local/share/timer/negative_mode.flag
```

Nothing timer-owned is created in `/tmp` — the only `/tmp` path involved is
mpv's own IPC socket, which mpv creates. Override the location with
`TIMER_STATE_DIR` if you want it elsewhere; the script refuses to guess if
neither that, `XDG_DATA_HOME` nor `HOME` is set, rather than falling back
to somewhere ephemeral. `TIMER_TICK_SECONDS` (default `1`) and
`TIMER_MPV_SOCKET` (default `/tmp/mpvsocket`) are the only other knobs.

## Dependencies

Bash, plus coreutils/util-linux basics (`flock`, `pgrep`/`pkill`). Optional
tools enable their detector/dialog and degrade gracefully without them:
`xdotool` (window matching/closing), `playerctl` or `gdbus` (real
YouTube playing state over MPRIS), `socat` + `jq` (mpv pause state),
`pactl` (sound check / browser-stream detection — a paused app is silent),
`zenity` (dialogs; without it, messages go to stdout/stderr and prompts are
unavailable). X11 assumed when window matching is used.
