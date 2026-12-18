#!/bin/bash

# Internet connection monitor with notifications
# Press Ctrl+C to exit with connection status summary

# Configuration
CHECK_HOST="8.8.8.8"
CHECK_INTERVAL=5  # seconds between checks
PING_OPTS="-c1 -w2"

# State tracking
last_state="unknown"
current_state="unknown"
notifications_enabled=true

# Function to check internet connection
check_connection() {
    if ping $PING_OPTS "$CHECK_HOST" >/dev/null 2>&1; then
        echo "✅ Connected"
    else
        echo "❌ Disconnected"
    fi
}

# Function to send notification
send_notification() {
    local urgency=$1 title=$2 message=$3
    local urgency_byte=1

    if [ "$notifications_enabled" = false ]; then
        return
    fi

    if command -v notify-send >/dev/null 2>&1; then
        notify-send -u "$urgency" -i network-wireless -- "$title" "$message"
    elif command -v gdbus >/dev/null 2>&1; then
        if [ "$urgency" = critical ]; then
            urgency_byte=2
        fi
        gdbus call --session --timeout 5 --dest org.freedesktop.Notifications \
            --object-path /org/freedesktop/Notifications \
            --method org.freedesktop.Notifications.Notify -- \
            "Ping Monitor" 0 network-wireless "$title" "$message" '[]' \
            "{'urgency': <byte $urgency_byte>}" -1 >/dev/null
    else
        echo 'Desktop notifications require notify-send or gdbus. On Lubuntu, install libnotify-bin to get notify-send.' >&2
        notifications_enabled=false
    fi
}

# Function to set terminal title
set_terminal_title() {
    local status=$1
    # Escape sequence to set terminal title
    echo -ne "\033]0; ${status}\007"
}

# Function to handle Ctrl+C
cleanup() {
    echo -e "\n\n=== ⚠️ Internet Monitor Stopped ==="
    echo "Final status: Internet is $current_state"
    echo "Press Enter to close this terminal"

    # Show final notification
    send_notification critical "Internet Monitor Stopped" "Final status: Internet is $current_state"

    exit 0
}

# Set up Ctrl+C trap
trap cleanup SIGINT

echo "=== Internet Connection Monitor ==="
echo "Monitoring connection to $CHECK_HOST every ${CHECK_INTERVAL}s"
echo "Press Ctrl+C to stop and see final status"
echo "-----------------------------------"

# Initial check
current_state=$(check_connection)
echo "Initial status: Internet is $current_state"
set_terminal_title "$current_state"
send_notification normal "Internet Status" "$current_state"
last_state="$current_state"

# Main monitoring loop
while true; do
    sleep $CHECK_INTERVAL

    current_state=$(check_connection)

    # Only notify on state change
    if [ "$current_state" != "$last_state" ]; then
        echo "[$(date '+%H:%M:%S')] Status changed: $last_state -> $current_state"
        send_notification normal "Internet Status" "$current_state"
        set_terminal_title "$current_state"
        last_state="$current_state"
    fi
done
