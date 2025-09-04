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

# Verify dependencies including gunicorn
echo "Verifying dependencies..."
python -c "import flask, sqlite3, PyPDF2, pytesseract, gunicorn; print('Dependencies OK')" 2>/dev/null
if [ $? -ne 0 ]; then
    echo "Dependencies missing. Reinstalling..."
    pip install -r requirements.txt
fi

# Generate timestamp for log files
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')

echo "Starting Document Indexing Application (GUNICORN)..."
echo "Web App: http://localhost:5005"
echo "API: http://localhost:5006"
echo "Logs: logs/gunicorn_app_${TIMESTAMP}.log and logs/gunicorn_api_${TIMESTAMP}.log"

# Start the web app with Gunicorn
echo ""
echo "Starting Web App with Gunicorn..."
gunicorn --bind localhost:5005 --workers 2 --threads 2 --timeout 300 --keep-alive 2 \
         --log-level info --access-logfile logs/gunicorn_app_access_${TIMESTAMP}.log \
         --error-logfile logs/gunicorn_app_error_${TIMESTAMP}.log \
         --log-file logs/gunicorn_app_${TIMESTAMP}.log \
         --daemon --pid logs/gunicorn_app.pid \
         app:app >/dev/null 2>&1

echo "Web app started with Gunicorn"

echo ""
echo "Starting API with Gunicorn..."
gunicorn --bind localhost:5006 --workers 2 --threads 2 --timeout 300 --keep-alive 2 \
         --log-level info --access-logfile logs/gunicorn_api_access_${TIMESTAMP}.log \
         --error-logfile logs/gunicorn_api_error_${TIMESTAMP}.log \
         --log-file logs/gunicorn_api_${TIMESTAMP}.log \
         --daemon --pid logs/gunicorn_api.pid \
         api:api >/dev/null 2>&1

echo "API started with Gunicorn"

# Get PIDs for monitoring
if [ -f "logs/gunicorn_app.pid" ]; then
    APP_PID=$(cat logs/gunicorn_app.pid)
    echo "Web app master PID: $APP_PID"
fi

if [ -f "logs/gunicorn_api.pid" ]; then
    API_PID=$(cat logs/gunicorn_api.pid)
    echo "API master PID: $API_PID"
fi

echo $TIMESTAMP > logs/current_session.txt

echo ""
echo "========================================="
echo "Services started with Gunicorn!"
echo "========================================="
echo "Web App: http://localhost:5005 (2 workers, 2 threads each)"
echo "API:     http://localhost:5006 (2 workers, 2 threads each)"
echo "========================================="
echo "Commands:"
echo "  ./stop_production.sh - Stop production services"
echo "  ./view_logs.sh     - View logs"
echo "========================================="
echo ""
echo "Production features:"
echo "- Gunicorn WSGI server (enterprise-grade)"
echo "- Multiple worker processes"
echo "- Thread-based concurrency"
echo "- Comprehensive logging (access, error, general)"
echo "- Process management with PID files"
echo ""

exit 0