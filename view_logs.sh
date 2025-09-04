#!/bin/bash

echo "Document Indexing Application Logs"
echo "=================================="

if [ ! -d "logs" ]; then
    echo "No logs directory found. Run ./start.sh first."
    exit 1
fi

# Get the latest log files
LATEST_APP_LOG=$(ls -t logs/app_*.log 2>/dev/null | head -1)
LATEST_API_LOG=$(ls -t logs/api_*.log 2>/dev/null | head -1)

if [ -z "$LATEST_APP_LOG" ] && [ -z "$LATEST_API_LOG" ]; then
    echo "No log files found."
    exit 1
fi

echo "Available commands:"
echo "  1) View latest app logs"
echo "  2) View latest API logs"
echo "  3) View both logs (side by side)"
echo "  4) Tail app logs (live)"
echo "  5) Tail API logs (live)"
echo "  6) Search logs for errors"
echo "  7) List all log files"

read -p "Select option (1-7): " choice

case $choice in
    1)
        if [ -n "$LATEST_APP_LOG" ]; then
            echo "=== Latest App Log: $LATEST_APP_LOG ==="
            cat "$LATEST_APP_LOG"
        else
            echo "No app log files found."
        fi
        ;;
    2)
        if [ -n "$LATEST_API_LOG" ]; then
            echo "=== Latest API Log: $LATEST_API_LOG ==="
            cat "$LATEST_API_LOG"
        else
            echo "No API log files found."
        fi
        ;;
    3)
        if [ -n "$LATEST_APP_LOG" ] && [ -n "$LATEST_API_LOG" ]; then
            echo "=== App Log (Left) | API Log (Right) ==="
            paste <(cat "$LATEST_APP_LOG") <(cat "$LATEST_API_LOG") | column -t -s $'\t'
        else
            echo "Both log files not available."
        fi
        ;;
    4)
        if [ -n "$LATEST_APP_LOG" ]; then
            echo "=== Tailing App Log: $LATEST_APP_LOG ==="
            tail -f "$LATEST_APP_LOG"
        else
            echo "No app log file found."
        fi
        ;;
    5)
        if [ -n "$LATEST_API_LOG" ]; then
            echo "=== Tailing API Log: $LATEST_API_LOG ==="
            tail -f "$LATEST_API_LOG"
        else
            echo "No API log file found."
        fi
        ;;
    6)
        echo "=== Searching for errors in all logs ==="
        grep -i "error\|exception\|traceback\|failed" logs/*.log 2>/dev/null || echo "No errors found."
        ;;
    7)
        echo "=== All Log Files ==="
        ls -la logs/
        ;;
    *)
        echo "Invalid option."
        ;;
esac