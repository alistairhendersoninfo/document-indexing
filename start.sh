#!/bin/bash

# Check if virtual environment exists
if [ ! -d "venv" ]; then
    echo "Virtual environment not found. Running installation..."
    ./install.sh
    if [ $? -ne 0 ]; then
        echo "Installation failed. Please check install.sh"
        exit 1
    fi
fi

# Create logs directory
mkdir -p logs

# Activate virtual environment
echo "Activating virtual environment..."
source venv/bin/activate

# Verify key dependencies
echo "Verifying dependencies..."
python -c "import flask, sqlite3, PyPDF2, pytesseract; print('Dependencies OK')" 2>/dev/null
if [ $? -ne 0 ]; then
    echo "Dependencies missing. Reinstalling..."
    pip install -r requirements.txt
fi

# Generate timestamp for log files
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')

echo "Starting Document Indexing Application (PRODUCTION MODE)..."
echo "Web App: http://localhost:5005"
echo "API: http://localhost:5006"
echo "Logs: logs/app_${TIMESTAMP}.log and logs/api_${TIMESTAMP}.log"
echo ""
echo "Using Waitress WSGI server (production-ready, no warnings)"

# Start the web app in background with logging
echo ""
echo "Starting Web App..."
(python app.py 2>&1 | tee logs/app_${TIMESTAMP}.log) &
sleep 1
APP_PID=$(pgrep -f "python.*app\.py" | tail -1)

echo ""
echo "Starting API..."
(python api.py 2>&1 | tee logs/api_${TIMESTAMP}.log) &
sleep 1
API_PID=$(pgrep -f "python.*api\.py" | tail -1)

# Save actual Python PIDs to file for stop script
if [ -n "$APP_PID" ]; then
    echo $APP_PID > logs/app.pid
    echo "Web app PID saved: $APP_PID"
fi

if [ -n "$API_PID" ]; then
    echo $API_PID > logs/api.pid
    echo "API PID saved: $API_PID"
fi

echo $TIMESTAMP > logs/current_session.txt

echo ""
echo "========================================="
echo "Services started successfully!"
echo "========================================="
echo "Web App PID: $APP_PID → http://localhost:5005"
echo "API PID:     $API_PID → http://localhost:5006"
echo "========================================="
echo "Commands:"
echo "  ./stop.sh       - Stop all services"
echo "  ./view_logs.sh  - View logs"
echo "  tail -f logs/app_${TIMESTAMP}.log  - Follow app logs"
echo "  tail -f logs/api_${TIMESTAMP}.log  - Follow API logs"
echo "========================================="
echo ""

# Exit immediately - services run in background
exit 0