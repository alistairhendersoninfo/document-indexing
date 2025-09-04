#!/bin/bash

echo "Stopping Document Indexing Application..."

# Function to kill process and its children
kill_process_tree() {
    local pid=$1
    local signal=${2:-TERM}
    
    if ps -p $pid > /dev/null 2>&1; then
        # Get child processes
        local children=$(pgrep -P $pid 2>/dev/null)
        
        # Kill children first
        for child in $children; do
            kill_process_tree $child $signal
        done
        
        # Kill the main process
        kill -$signal $pid 2>/dev/null
        echo "Killed process $pid"
    fi
}

# Try to read PIDs from files first
if [ -f "logs/app.pid" ]; then
    SAVED_APP_PID=$(cat logs/app.pid 2>/dev/null)
    echo "Saved app PID: $SAVED_APP_PID"
fi

if [ -f "logs/api.pid" ]; then
    SAVED_API_PID=$(cat logs/api.pid 2>/dev/null)
    echo "Saved API PID: $SAVED_API_PID"
fi

# Find all running Python processes for our apps
echo "Searching for running services..."

# Find app.py processes
APP_PIDS=$(pgrep -f "python.*app\.py" | tr '\n' ' ')
if [ -n "$APP_PIDS" ]; then
    echo "Found app.py processes: $APP_PIDS"
    for pid in $APP_PIDS; do
        kill_process_tree $pid TERM
    done
    echo "✓ Web app stopped"
fi

# Find api.py processes  
API_PIDS=$(pgrep -f "python.*api\.py" | tr '\n' ' ')
if [ -n "$API_PIDS" ]; then
    echo "Found api.py processes: $API_PIDS"
    for pid in $API_PIDS; do
        kill_process_tree $pid TERM
    done
    echo "✓ API stopped"
fi

# Kill any tee processes that might be logging
TEE_PIDS=$(pgrep -f "tee.*logs/.*\.log" | tr '\n' ' ')
if [ -n "$TEE_PIDS" ]; then
    echo "Stopping logging processes: $TEE_PIDS"
    for pid in $TEE_PIDS; do
        kill $pid 2>/dev/null
    done
fi

# Also try saved PIDs if they exist and are still running
if [ -n "$SAVED_APP_PID" ] && ps -p $SAVED_APP_PID > /dev/null 2>&1; then
    echo "Stopping saved app PID: $SAVED_APP_PID"
    kill_process_tree $SAVED_APP_PID TERM
fi

if [ -n "$SAVED_API_PID" ] && ps -p $SAVED_API_PID > /dev/null 2>&1; then
    echo "Stopping saved API PID: $SAVED_API_PID"
    kill_process_tree $SAVED_API_PID TERM
fi

# Wait for graceful shutdown
sleep 3

# Force kill any remaining processes
echo "Checking for remaining processes..."
REMAINING_APP=$(pgrep -f "python.*app\.py")
if [ -n "$REMAINING_APP" ]; then
    echo "Force killing app processes: $REMAINING_APP"
    pkill -9 -f "python.*app\.py"
fi

REMAINING_API=$(pgrep -f "python.*api\.py")
if [ -n "$REMAINING_API" ]; then
    echo "Force killing API processes: $REMAINING_API"
    pkill -9 -f "python.*api\.py"
fi

# Clean up PID files
rm -f logs/app.pid logs/api.pid

# Show final log locations
if [ -f "logs/current_session.txt" ]; then
    TIMESTAMP=$(cat logs/current_session.txt)
    echo ""
    echo "Session logs saved:"
    echo "- logs/app_${TIMESTAMP}.log"
    echo "- logs/api_${TIMESTAMP}.log"
fi

echo "All services stopped."