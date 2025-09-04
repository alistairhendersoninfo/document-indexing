# Installation Guide

## System Requirements
- **Operating System**: Ubuntu 18.04+ or Debian 10+ (with apt-get)
- **Python**: 3.8+ (with venv support)
- **Memory**: Minimum 2GB RAM
- **Storage**: 1GB free space for application and dependencies
- **Network**: Internet access for package downloads

## Automatic Installation

1. **Run the installer script (recommended):**
   ```bash
   chmod +x install.sh
   ./install.sh
   ```
   This will install ALL required dependencies automatically.

2. **Test the installation:**
   ```bash
   ./test_setup.sh
   ```

3. **Start the application:**
   ```bash
   ./start.sh
   ```

## What Gets Installed

### System Packages (via apt-get)
- **python3, python3-venv, python3-full, python3-pip, python3-dev** - Python runtime and development tools
- **poppler-utils** - PDF processing tools including `pdftotext -layout` (CRITICAL for invoice layout preservation)
- **tesseract-ocr, tesseract-ocr-eng, libtesseract-dev** - OCR text extraction from images
- **nginx** - Web server for production deployment
- **nodejs, npm** - JavaScript runtime and package manager
- **build-essential, curl** - Build tools and utilities

### Python Packages (in virtual environment)
- **Flask 2.3.3** - Web framework
- **Flask-CORS 4.0.0** - Cross-origin resource sharing
- **PyPDF2 3.0.1** - PDF text extraction (fallback)
- **pytesseract 0.3.10** - OCR interface
- **Pillow 10.0.1** - Image processing
- **pdf2image 1.16.3** - PDF to image conversion
- **reportlab 4.0.4** - PDF generation and annotation

## Manual Installation (if automatic fails)

```bash
# 1. Install system dependencies
sudo apt-get update
sudo apt-get install -y python3 python3-venv python3-full python3-pip python3-dev build-essential
sudo apt-get install -y poppler-utils tesseract-ocr tesseract-ocr-eng libtesseract-dev
sudo apt-get install -y nginx nodejs npm curl

# 2. Create virtual environment
python3 -m venv venv
source venv/bin/activate

# 3. Install Python packages
pip install -r requirements.txt

# 4. Create directories
mkdir -p uploads database static/css static/js logs

# 5. Initialize database
python -c "from app import DatabaseManager; DatabaseManager()"
```

## Application Architecture
- **Web App (port 5005)**: User interface with training and detection modes
- **API Server (port 5006)**: Backend services for PDF processing and data management
- **SQLite Database**: Stores suppliers, mappings, and processed documents
- **Virtual Environment**: Isolated Python dependencies in `./venv/`
- **Logging System**: Timestamped logs in `./logs/` directory

## Key Features Enabled by Dependencies
- **pdftotext -layout**: Preserves invoice column structure (primary extraction method)
- **tesseract OCR**: Fallback for scanned or image-based PDFs
- **reportlab**: Generates annotated PDFs with summaries
- **Virtual environment**: Prevents system Python conflicts

## Troubleshooting
- Run `./test_setup.sh` to verify all dependencies
- Check logs in `./logs/` directory for errors
- Use `./view_logs.sh` for interactive log viewing
- Ensure ports 5005 and 5006 are available