/// The shell script the hotspot LaunchDaemon runs. HotspotManager installs it
/// to /Library/Scripts whenever it writes the daemon plist, so the installed
/// copy always matches the app.
enum HotspotDaemonScript {

    /// Root-only directory where the daemon keeps the last hotspot password
    /// that joined.
    static let stateDirectory = "/var/db/NotchKit"
    static let savedPasswordPath = stateDirectory + "/hotspot-password"

    static let source = #"""
#!/bin/bash
# Keeps Wi-Fi on one iPhone hotspot for as long as the LaunchDaemon is loaded.
# Installed by NotchKit. Arguments: SSID, path of the NotchKit binary. An
# optional password override comes in the HOTSPOT_PASSWORD environment
# variable, which other users cannot read the way they can read arguments.

SSID="$1"
WAKER="$2"
PW_OVERRIDE="$HOTSPOT_PASSWORD"
unset HOTSPOT_PASSWORD

# Root-owned directory, so no other user can pre-place a file or symlink at
# the log path.
LOGDIR="/Library/Logs/NotchKit"
LOGFILE="$LOGDIR/auto-hotspot.log"
# The last password that joined, with its SSID. Reading the keychain shows the
# user a prompt every time, so the daemon reads it only when this file has no
# password for the SSID.
STATEDIR="\#(stateDirectory)"
PWFILE="\#(savedPasswordPath)"
# macOS redacts the SSID from every command-line tool, so the gateway address
# identifies the network. iPhone Personal Hotspot always uses this one.
HOTSPOT_ROUTER="172.20.10.1"
POLL_SECONDS=5
FAST_RETRY_SECONDS=10
SLOW_RETRY_SECONDS=30
FAST_ATTEMPTS=6
JOIN_TIMEOUT_SECONDS=25
DHCP_WAIT_SECONDS=15
JOIN_TRIES_AFTER_WAKE=3
WAKE_TIMEOUT_SECONDS=25
KEYCHAIN_TIMEOUT_SECONDS=120
SETTLE_SECONDS=15
MAX_LOG_LINES=1000

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $1" >> "$LOGFILE"
    if (( $(wc -l < "$LOGFILE") > MAX_LOG_LINES )); then
        local trimmed
        trimmed=$(mktemp "$LOGDIR/auto-hotspot.XXXXXX") || return
        tail -n $((MAX_LOG_LINES / 2)) "$LOGFILE" > "$trimmed" \
            && chown root:admin "$trimmed" && chmod 640 "$trimmed" && mv "$trimmed" "$LOGFILE"
    fi
}

# Logs a state only when it changes, so a steady state writes one line.
last_state=""
state() {
    [ "$1" = "$last_state" ] && return
    last_state="$1"
    log "$1"
}

wifi_device() {
    networksetup -listnetworkserviceorder \
        | sed -En 's/^\(Hardware Port: (Wi-Fi|AirPort).* Device: (en[0-9]+)\)$/\2/p' \
        | head -1
}

ethernet_active() {
    local dev
    for dev in $(networksetup -listnetworkserviceorder \
        | sed -En 's/^\(Hardware Port: .*(Ethernet|LAN).* Device: (en[0-9]+)\)$/\2/p'); do
        ifconfig "$dev" 2>/dev/null | grep -q 'status: active' && return 0
    done
    return 1
}

wifi_on() {
    networksetup -getairportpower "$1" 2>/dev/null | grep -q 'On$'
}

on_hotspot() {
    [ "$(ipconfig getoption "$1" router 2>/dev/null)" = "$HOTSPOT_ROUTER" ]
}

# Prints the id of the user logged in at the screen, or nothing at the login
# window.
# Verbose mode makes ipconfig getsummary print the real SSID instead of
# <redacted>, for every process on the Mac. It goes back off straight after
# the read so other apps cannot use it to skip the Location Services check.
current_ssid() {
    local summary
    ipconfig setverbose 1 2>/dev/null
    summary=$(ipconfig getsummary "$1" 2>/dev/null)
    ipconfig setverbose 0 2>/dev/null
    printf '%s\n' "$summary" \
        | sed -En 's/^ *SSID : (.*)$/\1/p' | head -1 | tr -d '[:cntrl:]'
}

console_uid() {
    local uid
    uid=$(stat -f %u /dev/console 2>/dev/null)
    [ -n "$uid" ] && [ "$uid" != "0" ] && echo "$uid"
}

# Asks the iPhone over Continuity to switch its hotspot on, which an idle
# phone needs before a join can find it. Prints the hotspot password. The
# binary is writable by its owner, so it runs only as that owner: never as
# root, and never as another user who happens to be logged in.
wake_hotspot() {
    local uid
    [ -x "$WAKER" ] || return 1
    uid=$(console_uid) || return 1
    [ "$(stat -f %u "$WAKER" 2>/dev/null)" = "$uid" ] || return 1
    # The time limit covers a binary that does not know the flag and would
    # start the whole app instead of answering.
    # shellcheck disable=SC2046
    launchctl asuser "$uid" sudo -u "#$uid" \
        $(time_limit "$WAKE_TIMEOUT_SECONDS") "$WAKER" --wake-hotspot "$SSID" 2>/dev/null
}

# Prints the words that put a time limit of $1 seconds on a command, or
# nothing on a macOS without the timeout tool. Callers leave it unquoted.
time_limit() {
    [ -x /usr/bin/timeout ] && echo "/usr/bin/timeout $1"
}

# The keychain hands out the Wi-Fi password inside the console user's login
# session and returns nothing in the daemon's own session, so the lookup runs
# through launchctl asuser. macOS asks the user to allow it each time, and the
# time limit stops an unanswered prompt from stalling the daemon.
keychain_password() {
    local uid
    uid=$(console_uid) || return
    # shellcheck disable=SC2046
    launchctl asuser "$uid" $(time_limit "$KEYCHAIN_TIMEOUT_SECONDS") \
        security find-generic-password -wa "$SSID" /Library/Keychains/System.keychain 2>/dev/null
}

# Prints the saved password if it was saved for this SSID.
saved_password() {
    local saved_ssid saved_pw
    [ -f "$PWFILE" ] && [ ! -L "$PWFILE" ] || return
    { IFS= read -r saved_ssid && IFS= read -r saved_pw; } < "$PWFILE" || return
    [ "$saved_ssid" = "$SSID" ] && printf '%s' "$saved_pw"
}

# Keeps a password that joined, in memory and on disk, so neither a later join
# nor a restart of the daemon needs the keychain.
remember_password() {
    local tmp
    [ -n "$1" ] || return
    known_pw="$1"
    [ "$1" = "$(saved_password)" ] && return
    prepare_state || return
    tmp=$(mktemp "$STATEDIR/hotspot-password.XXXXXX") || return
    if printf '%s\n%s\n' "$SSID" "$1" > "$tmp"; then
        mv -f "$tmp" "$PWFILE"
    else
        rm -f "$tmp"
    fi
}

# Sets pw to the password for the next join and tries to the number of join
# attempts. The phone's own answer comes first. Without it, the override, then
# the last password that joined, which also covers the login window. The
# keychain comes last and at most once per run, because each read prompts.
pick_password() {
    tries=1
    if pw=$(wake_hotspot) && [ -n "$pw" ]; then
        # The phone takes a moment to start broadcasting after it answers.
        tries=$JOIN_TRIES_AFTER_WAKE
    elif [ -n "$PW_OVERRIDE" ]; then
        pw="$PW_OVERRIDE"
    elif [ -n "$known_pw" ]; then
        pw="$known_pw"
    elif (( keychain_read == 0 )); then
        keychain_read=1
        pw=$(keychain_password)
        known_pw="$pw"
    else
        pw=""
    fi
}

# Prints networksetup's error text. It exits 0 even when the join fails, so
# empty output is the only sign of success.
join() {
    local dev="$1" pw="$2"
    if [ -z "$pw" ]; then
        echo "No password for '$SSID'"
    else
        $(time_limit "$JOIN_TIMEOUT_SECONDS") \
            networksetup -setairportnetwork "$dev" "$SSID" "$pw" 2>&1
    fi
}

wait_for_hotspot() {
    local dev="$1" waited=0
    while (( waited < DHCP_WAIT_SECONDS )); do
        on_hotspot "$dev" && return 0
        sleep 1
        waited=$((waited + 1))
    done
    return 1
}

# Waits until Wi-Fi has a gateway, or SETTLE_SECONDS pass.
wait_for_router() {
    local dev="$1" waited=0
    while (( waited < SETTLE_SECONDS )); do
        [ -n "$(ipconfig getoption "$dev" router 2>/dev/null)" ] && return 0
        sleep 1
        waited=$((waited + 1))
    done
    return 1
}

notify() {
    local uid name="${SSID//\\/\\\\}"
    name="${name//\"/\\\"}"
    uid=$(console_uid) || return
    launchctl asuser "$uid" osascript \
        -e "display notification \"Connected to hotspot $name\" with title \"Network Connected\"" \
        >/dev/null 2>&1
}

# Makes sure the log goes to a real root-owned directory and file, never
# through a symlink someone else placed.
prepare_log() {
    mkdir -p "$LOGDIR" || return 1
    [ ! -L "$LOGDIR" ] && [ "$(stat -f %u "$LOGDIR")" = "0" ] || return 1
    chmod 755 "$LOGDIR"
    if [ -e "$LOGFILE" ] || [ -L "$LOGFILE" ]; then
        [ -f "$LOGFILE" ] && [ ! -L "$LOGFILE" ] && [ "$(stat -f %u "$LOGFILE")" = "0" ] || return 1
    else
        touch "$LOGFILE" || return 1
    fi
    # The log names every network Wi-Fi joins, which shows where the Mac has
    # been, so only root and admins can read it.
    chown root:admin "$LOGFILE" && chmod 640 "$LOGFILE"
}

# The saved password lives in a real root-owned directory that only root can
# open.
prepare_state() {
    mkdir -p "$STATEDIR" || return 1
    [ ! -L "$STATEDIR" ] && [ "$(stat -f %u "$STATEDIR")" = "0" ] || return 1
    chmod 700 "$STATEDIR"
}

main() {
    prepare_log || exit 1
    if [ -z "$SSID" ]; then
        log "No SSID configured, exiting"
        exit 1
    fi
    # Control characters in the name would break the one-line log format.
    log "--- Watching (hotspot=$(printf '%s' "$SSID" | tr -d '[:cntrl:]'), poll=${POLL_SECONDS}s) ---"
    # The previous version left verbose mode on until reboot.
    ipconfig setverbose 0 2>/dev/null

    local dev router last_router="" attempts=0 error pw settled=0 tries
    local ssid last_ssid="" keychain_read=0 known_pw
    known_pw=$(saved_password)
    while true; do
        dev=$(wifi_device)
        if [ -z "$dev" ]; then
            state "No Wi-Fi interface"
            sleep "$SLOW_RETRY_SECONDS"
            continue
        fi
        if ! wifi_on "$dev"; then
            state "Wi-Fi off"
            attempts=0
            settled=0
            sleep "$POLL_SECONDS"
            continue
        fi
        ssid=$(current_ssid "$dev")
        if [ "$ssid" != "$last_ssid" ]; then
            last_ssid="$ssid"
            log "Wi-Fi network: ${ssid:-none}"
        fi
        if on_hotspot "$dev"; then
            state "On hotspot"
            attempts=0
            settled=0
            sleep "$POLL_SECONDS"
            continue
        fi
        if ethernet_active; then
            state "On ethernet"
            attempts=0
            sleep "$POLL_SECONDS"
            continue
        fi

        router=$(ipconfig getoption "$dev" router 2>/dev/null)

        # No gateway usually means macOS is mid-join, after wake or after
        # Wi-Fi turns on. A join now would collide with it and hang until the
        # timeout, so let macOS finish first.
        if [ -z "$router" ] && (( settled == 0 )); then
            settled=1
            wait_for_router "$dev"
            continue
        fi

        # A new network means the surroundings changed, so retry fast again.
        if [ "$router" != "$last_router" ]; then
            attempts=0
            last_router="$router"
        fi
        attempts=$((attempts + 1))

        (( attempts == 1 )) && state "Off hotspot, joining"
        pick_password

        while true; do
            error=$(join "$dev" "$pw" | head -1)
            tries=$((tries - 1))
            if [ -z "$error" ] || (( tries <= 0 )); then break; fi
            sleep 3
        done

        if [ -z "$error" ] && wait_for_hotspot "$dev"; then
            remember_password "$pw"
            last_state="On hotspot"
            log "Joined hotspot (attempt $attempts)"
            notify
            attempts=0
            continue
        fi

        state "Join failed: ${error:-no address from hotspot}"
        if (( attempts <= FAST_ATTEMPTS )); then
            sleep "$FAST_RETRY_SECONDS"
        else
            sleep "$SLOW_RETRY_SECONDS"
        fi
    done
}

main
"""#
}
