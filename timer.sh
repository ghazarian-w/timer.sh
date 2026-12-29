#!/bin/bash

exec 200>/tmp/.entertainment_timer.lock
flock -o -n 200

#Main script for running a timer that tracks entertainments and decreases as they are watched.

CONSOLE_FLAG="/tmp/external_console_tracking.flag"
LAST_ACTIVE_FILE="/tmp/.timer_last_active"

### Intercept the toggle command
if [[ "$1" == "-c" || "$1" == "--console" ]]; then
    if [[ -f "$CONSOLE_FLAG" ]]; then
        rm -f "$CONSOLE_FLAG"
        zenity --info --title="Timer" --text="🛑 External Console tracking STOPPED" --timeout=3 2>/dev/null || echo "Console tracking STOPPED"
    else
        touch "$CONSOLE_FLAG"
        echo "$(date +%s):Console" > "$LAST_ACTIVE_FILE"
        zenity --info --title="Timer" --text="▶️ External Console tracking STARTED" --timeout=3 2>/dev/null || echo "Console tracking STARTED"
    fi
    exit 0
fi

### SOURCES/VARIABLES ###

source "$SFo/SharedFunctions" || { echo "Error: SharedFunctions not found"; exit 1; }
source mplayer-with-status.sh || { echo "Error: mplayer-with-status.sh not found"; exit 1; }

declare -A APPS=(
    ["mgba"]="mGBA:name"
    [" - Youtube"]="YouTube:name"
    ["mplayer"]="MPlayer:class"
    [" mpv"]="MPV:mpv"
    ["$CONSOLE_FLAG"]="Console:flag"
    ["MangaYouKnow"]="MangaYouKnow:name"
    ["steam"]="Steam:class"
    ["prismlauncher"]="Prism Launcher:class"
    ["mangayomi"]="Mangayomi:class"
)

### VALIDATION & SETUP ###

# Required external tools
REQUIRED_TOOLS=("xdotool" "socat" "jq" "zenity")

for tool in "${REQUIRED_TOOLS[@]}"; do
    if ! command -v "$tool" &>/dev/null; then
        echo "ERROR: Required tool '$tool' is not installed or not in PATH." >&2
        exit 1
    fi
done

[[ ! -f "$countFile" ]] && echo 0 > "$countFile"
[[ ! -f "$reserveCount" ]] && echo 0 > "$reserveCount"

timeCount=$(<"$countFile")
if ! [[ "$timeCount" =~ ^[0-9]+$ ]]; then
    echo "Invalid value in $countFile, resetting..." >&2
    echo 0 > "$countFile"
    timeCount=0
fi

### FUNCTIONS ####

read_counts() {
    timeCount=$(cat "$countFile")
    timeReserve=$(cat "$reserveCount")
    # Sanitize
    [[ $timeCount =~ ^[0-9]+$ ]] || timeCount=0
    [[ $timeReserve =~ ^[0-9]+$ ]] || timeReserve=0
}

log_action() {
    echo "[$(date '+%F %T')] Count: $timeDisplay $*" >> "$timerLog"
}

incrementCount() {
# Update the count but log the action only every 60 seconds
    echo $(($timeCount-$freq)) > $countFile
    echo "$(date +%s):$displayApp" > "$LAST_ACTIVE_FILE"
    if (($timeCount % 60 == 0)); then
        log_action "Removed 60s for $displayApp"
    fi
    if [ "$timeCount" -le 0 ]; then
        if [ "$timeReserve" -ge 3600 ]; then
            echo $(($timeCount+3600)) > $countFile
            #the following line avoids closure if and when count is taken off reserve
            timeCount=3600
            echo $(($timeReserve-3600)) > $reserveCount
        else
            log_action "No time or reserve left for $displayApp. Enforcing stop."
        fi
    fi
}

closeTrackedApp() {
    if [ "$1" != "-n" ] && [ "$timeCount" -le 0 ] && [ "$timeReserve" -le 3600 ]; then
        xdotool search --limit 1 --name "$app" windowactivate 2>/dev/null || true
        sleep 0.5

        case "$app" in
            " - Youtube")
                xdotool key --clearmodifiers ctrl+w
                ;;
            mplayer|mpv)
                xdotool search --limit 1 --class "$app" windowactivate 2>/dev/null && sleep 1 && xdotool key q
                ;;
            MangaYouKnow)
                xdotool search --limit 1 --name MangaYouKnow windowactivate 2>/dev/null && sleep 1 && pkill -SIGTERM manga-you-know-
                ;;
            "external_console")
            zenity --error --width=400 --title="TIME IS UP" \
                --text="You have run out of time!\n\nTurn off the $displayApp NOW!" 2>/dev/null || true
            ;;
            *)
                zenity --warning --timeout=10 --title="Time Limit Reached" \
                    --text="You've exceeded your allowed time for $displayApp."
                ;;
        esac
        exec ModifyCounts.sh -h
    fi
}

is_mpv_playing() {
    local status
    status=$(echo '{ "command": ["get_property", "pause"] }' | socat - /tmp/mpvsocket | jq -r '.data')
    [[ "$status" == "false" ]]
}

is_there_sound() {
    pactl list sinks | grep -qE 'State: RUNNING'
}

### MAIN CODE ###

# Sleep for specified frequency
while true; do
    app=""
    sleep "$freq"
    read_counts

    for key in "${!APPS[@]}"; do
        IFS=':' read -r _app_name _method <<<"${APPS[$key]}"
        case $_method in
            name)
                if xdotool search --onlyvisible --limit 1 --name "$key" getwindowpid &>/dev/null && is_there_sound; then
                    app="$key"
                    displayApp="$_app_name"
                    break
                fi
                ;;
            class)
                if xdotool search --onlyvisible --limit 1 --class "$key" getwindowpid &>/dev/null && is_there_sound; then
                    app="$key"
                    displayApp="$_app_name"
                    break
                fi
                ;;
            mpv)
                if [[ -S /tmp/mpvsocket ]] && is_mpv_playing; then
                    app="mpv"
                    displayApp="MPV"
                    break
                fi
                ;;
            flag)
                if [[ -f "$key" ]]; then
                    app="external_console"
                    displayApp="$_name"
                    break
                fi
                ;;
        esac
    done

    if [[ -n "$app" ]]; then
        incrementCount "$1"
        closeTrackedApp "$1"
    fi

    #mplayer (detects if it plays)
    if pgrep mplayer >/dev/null && ! isPaused; then
        app=mplayer
        displayApp=Mplayer
        incrementCount "$1"
        closeTrackedApp "$1"
    fi

done
