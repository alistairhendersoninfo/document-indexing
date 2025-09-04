#!/bin/bash

echo "Stopping production services..."

# Function to stop gunicorn processes
stop_gunicorn() {
    local pid_file=$1
    local service_name=$2
    
    if [ -f "$pid_file" ]; then
        local master_pid=$(cat "$pid_file" 2>/dev/null)
        if [ -n "$master_pid" ] && ps -p $master_pid > /dev/null 2>&1; then
            echo "Stopping $service_name (Master PID: $master_pid)..."
            kill -TERM $master_pid
            
            # Wait for graceful shutdown
            local count=0
            while ps -p $master_pid > /dev/null 2>&1 && [ $count -lt 10 ]; do
                sleep 1
                count=$((count + 1))
            done
            
            # Force kill if still running
            if ps -p $master_pid > /dev/null 2>&1; then
                echo "Force killing $service_name..."
                kill -KILL $master_pid
            fi
            
            echo "✓ $service_name stopped"
            rm -f "$pid_file"
        else
            echo "✗ $service_name PID file exists but process not running"
            rm -f "$pid_file"
        fi
    else
        echo "✗ No PID file found for $service_name"
    fi
}

# Stop services using PID files
stop_gunicorn "logs/gunicorn_app.pid" "Web App"
stop_gunicorn "logs/gunicorn_api.pid" "API"

# Also kill any remaining gunicorn processes for our apps
echo ""
echo "Checking for remaining gunicorn processes..."
REMAINING_GUNICORN=$(pgrep -f "gunicorn.*\(app:app\|api:api\)" | tr '\n' ' ')
if [ -n "$REMAINING_GUNICORN" ]; then
    echo "Found remaining gunicorn processes: $REMAINING_GUNICORN"
    for pid in $REMAINING_GUNICORN; do
        kill -TERM $pid 2>/dev/null
    done
    
    # Wait and force kill if needed
    sleep 2
    STILL_RUNNING=$(pgrep -f "gunicorn.*\(app:app\|api:api\)" | tr '\n' ' ')
    if [ -n "$STILL_RUNNING" ]; then
        echo "Force killing remaining processes: $STILL_RUNNING"
        pkill -KILL -f "gunicorn.*\(app:app\|api:api\)"
    fi
    echo "✓ All gunicorn processes stopped"
else
    echo "✓ No remaining gunicorn processes found"
fi

# Show log locations
if [ -f "logs/current_session.txt" ]; then
    TIMESTAMP=$(cat logs/current_session.txt)
    echo ""
    echo "Session logs saved:"
    echo "- logs/gunicorn_app_${TIMESTAMP}.log (general)"
    echo "- logs/gunicorn_app_access_${TIMESTAMP}.log (access log)"
    echo "- logs/gunicorn_app_error_${TIMESTAMP}.log (error log)"
    echo "- logs/gunicorn_api_${TIMESTAMP}.log (general)"
    echo "- logs/gunicorn_api_access_${TIMESTAMP}.log (access log)"
    echo "- logs/gunicorn_api_error_${TIMESTAMP}.log (error log)"
fi

echo ""
echo "All production services stopped."