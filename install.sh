#!/bin/bash

echo "Installing Document Indexing Application..."
echo "=========================================="

# Check system requirements
echo "Checking system requirements..."

# Check if we're on a supported OS
if ! command -v apt-get &> /dev/null; then
    echo "Error: This installer requires a Debian/Ubuntu-based system with apt-get"
    exit 1
fi

# Check Python 3.8+
if command -v python3 &> /dev/null; then
    PYTHON_VERSION=$(python3 -c "import sys; print('.'.join(map(str, sys.version_info[:2])))")
    echo "Found Python $PYTHON_VERSION"
    if python3 -c "import sys; exit(0 if sys.version_info >= (3, 8) else 1)"; then
        echo "✓ Python version is compatible"
    else
        echo "Error: Python 3.8+ required, found $PYTHON_VERSION"
        exit 1
    fi
else
    echo "Error: Python 3 is required but not installed."
    echo "Install with: sudo apt-get install python3 python3-venv python3-full python3-pip"
    exit 1
fi

# Install system dependencies
echo ""
echo "Installing system dependencies..."
echo "This requires sudo privileges for package installation."

sudo apt-get update

# Core system packages
echo "Installing core system packages..."
sudo apt-get install -y \
    python3 \
    python3-venv \
    python3-full \
    python3-pip \
    python3-dev \
    build-essential

# PDF processing dependencies  
echo "Installing PDF processing tools..."
sudo apt-get install -y \
    poppler-utils \
    tesseract-ocr \
    tesseract-ocr-eng \
    libtesseract-dev \
    leptonica-progs

# Web server dependencies for production
echo "Installing web server tools..."
sudo apt-get install -y nginx curl

# Node.js and npm (for potential Tailwind CSS building)
echo "Installing Node.js and npm..."
if ! command -v node &> /dev/null; then
    curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
    sudo apt-get install -y nodejs
else
    NODE_VERSION=$(node --version)
    echo "Found Node.js $NODE_VERSION"
fi

# Verify installations
echo ""
echo "Verifying installations..."
echo "Python: $(python3 --version)"
echo "Pip: $(pip3 --version)"
echo "pdftotext: $(pdftotext -v 2>&1 | head -1)"
echo "tesseract: $(tesseract --version | head -1)"
echo "Node.js: $(node --version)"
echo "npm: $(npm --version)"

# Create virtual environment
echo "Creating Python virtual environment..."
python3 -m venv venv

# Activate virtual environment
source venv/bin/activate

# Install Python dependencies in virtual environment
echo "Installing Python dependencies in virtual environment..."
pip install -r requirements.txt

# Create necessary directories
mkdir -p uploads database static/css static/js logs

# Create basic CSS since Tailwind may not be available
echo "Creating CSS files..."
if [ ! -f "static/css/output.css" ]; then
    echo "/* Basic styles created by install script */" > static/css/output.css
    echo "CSS file created"
fi

# Initialize database
echo "Initializing database..."
python -c "from app import DatabaseManager; DatabaseManager()"

# Create systemd service files
echo "Creating systemd service files..."
cat > /tmp/document-indexing-app.service << EOF
[Unit]
Description=Document Indexing Web App
After=network.target

[Service]
Type=simple
User=$USER
WorkingDirectory=$(pwd)
Environment=PATH=$(pwd)/venv/bin:\$PATH
ExecStart=$(pwd)/venv/bin/python app.py
Restart=always

[Install]
WantedBy=multi-user.target
EOF

cat > /tmp/document-indexing-api.service << EOF
[Unit]
Description=Document Indexing API
After=network.target

[Service]
Type=simple
User=$USER
WorkingDirectory=$(pwd)
Environment=PATH=$(pwd)/venv/bin:\$PATH
ExecStart=$(pwd)/venv/bin/python api.py
Restart=always

[Install]
WantedBy=multi-user.target
EOF

echo "Service files created in /tmp/"
echo "To install services, run:"
echo "sudo cp /tmp/document-indexing-*.service /etc/systemd/system/"
echo "sudo systemctl daemon-reload"
echo "sudo systemctl enable document-indexing-app document-indexing-api"
echo "sudo systemctl start document-indexing-app document-indexing-api"

echo ""
echo "=========================================="
echo "Installation complete!"
echo "=========================================="
echo ""
echo "System Dependencies Installed:"
echo "- Python $(python3 --version | cut -d' ' -f2) with venv and dev tools"
echo "- poppler-utils (includes pdftotext with -layout option)"
echo "- tesseract-ocr with English language pack"
echo "- nginx web server"
echo "- Node.js $(node --version) and npm $(npm --version)"
echo "- Build tools and development libraries"
echo ""
echo "Application Setup:"
echo "- Python virtual environment created in ./venv/"
echo "- All Python packages installed in virtual environment"
echo "- Database schema ready"
echo "- Directory structure created"
echo "- Logging configured"
echo ""
echo "Quick Start:"
echo "  ./start.sh    # Start both services in background"
echo "  ./stop.sh     # Stop all services"
echo "  ./view_logs.sh # Monitor application logs"
echo "  ./test_setup.sh # Verify installation"
echo ""
echo "Application URLs:"
echo "  Web App: http://localhost:5005"
echo "  API:     http://localhost:5006"
echo ""
echo "For production deployment, see nginx.conf for reverse proxy setup."