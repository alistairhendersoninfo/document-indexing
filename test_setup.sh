#!/bin/bash

echo "Testing Document Indexing Application Setup..."

# Test 1: Check virtual environment
echo "1. Checking virtual environment..."
if [ -d "venv" ]; then
    echo "   ✓ Virtual environment exists"
    source venv/bin/activate
    echo "   ✓ Virtual environment activated"
else
    echo "   ✗ Virtual environment missing"
    echo "   Run: ./install.sh"
    exit 1
fi

# Test 2: Check Python dependencies
echo "2. Checking Python dependencies..."
python -c "
try:
    import flask
    import sqlite3
    import PyPDF2
    import pytesseract
    import PIL
    import pdf2image
    import reportlab
    print('   ✓ All Python dependencies available')
except ImportError as e:
    print(f'   ✗ Missing dependency: {e}')
    exit(1)
"

# Test 3: Check system dependencies
echo "3. Checking system dependencies..."

# Check pdftotext (most important for layout extraction)
if command -v pdftotext &> /dev/null; then
    echo "   ✓ pdftotext installed (poppler-utils)"
else
    echo "   ✗ pdftotext missing - CRITICAL for PDF layout extraction"
    echo "   Install with: sudo apt-get install poppler-utils"
fi

if command -v tesseract &> /dev/null; then
    echo "   ✓ Tesseract OCR installed"
else
    echo "   ✗ Tesseract OCR missing"
    echo "   Install with: sudo apt-get install tesseract-ocr"
fi

if command -v pdftoppm &> /dev/null; then
    echo "   ✓ pdftoppm installed (poppler-utils)"
else
    echo "   ✗ pdftoppm missing"
    echo "   Install with: sudo apt-get install poppler-utils"
fi

# Check Node.js and npm
if command -v node &> /dev/null; then
    NODE_VERSION=$(node --version)
    echo "   ✓ Node.js $NODE_VERSION installed"
else
    echo "   ✗ Node.js missing (optional for CSS building)"
fi

if command -v npm &> /dev/null; then
    NPM_VERSION=$(npm --version)
    echo "   ✓ npm $NPM_VERSION installed"
else
    echo "   ✗ npm missing (optional for CSS building)"
fi

# Check nginx
if command -v nginx &> /dev/null; then
    echo "   ✓ nginx installed"
else
    echo "   ✗ nginx missing (needed for production deployment)"
fi

# Test 4: Check directory structure
echo "4. Checking directory structure..."
for dir in uploads database static/css static/js logs templates; do
    if [ -d "$dir" ]; then
        echo "   ✓ $dir directory exists"
    else
        echo "   ✗ $dir directory missing"
        mkdir -p "$dir"
        echo "   ✓ Created $dir directory"
    fi
done

# Test 5: Check required files
echo "5. Checking required files..."
required_files=(
    "app.py"
    "api.py"
    "requirements.txt"
    "database/schema.sql"
    "static/css/output.css"
    "templates/base.html"
    "templates/index.html"
    "templates/training.html"
    "templates/detection.html"
)

for file in "${required_files[@]}"; do
    if [ -f "$file" ]; then
        echo "   ✓ $file exists"
    else
        echo "   ✗ $file missing"
    fi
done

# Test 6: Test database initialization
echo "6. Testing database initialization..."
python -c "
try:
    from app import DatabaseManager
    db = DatabaseManager()
    print('   ✓ Database initialization successful')
except Exception as e:
    print(f'   ✗ Database initialization failed: {e}')
"

# Test 7: Test imports
echo "7. Testing app imports..."
python -c "
try:
    import app
    import api
    print('   ✓ App modules import successfully')
except Exception as e:
    print(f'   ✗ Import failed: {e}')
"

echo ""
echo "Setup test complete!"
echo "If all tests pass, run: ./start.sh"