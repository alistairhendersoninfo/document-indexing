from flask import Flask, render_template, request, jsonify, redirect, url_for
from flask_cors import CORS
import sqlite3
import os
import json
import logging
from datetime import datetime
from werkzeug.utils import secure_filename
import PyPDF2
import pytesseract
from pdf2image import convert_from_path
from PIL import Image
import io
from reportlab.pdfgen import canvas
from reportlab.lib.pagesizes import letter

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s',
    handlers=[
        logging.StreamHandler(),
        logging.FileHandler(f'logs/app_{datetime.now().strftime("%Y%m%d_%H%M%S")}.log')
    ]
)
logger = logging.getLogger(__name__)

app = Flask(__name__)
CORS(app)
app.config['UPLOAD_FOLDER'] = 'uploads'
app.config['MAX_CONTENT_LENGTH'] = 16 * 1024 * 1024  # 16MB max file size

class DatabaseManager:
    def __init__(self, db_path='database/invoices.db'):
        self.db_path = db_path
        self.init_db()
    
    def init_db(self):
        os.makedirs(os.path.dirname(self.db_path), exist_ok=True)
        try:
            with open('database/schema.sql', 'r') as f:
                schema = f.read()
            
            conn = sqlite3.connect(self.db_path)
            conn.executescript(schema)
            conn.close()
            logger.info(f"Database initialized at {self.db_path}")
        except Exception as e:
            logger.error(f"Database initialization failed: {str(e)}")
            raise
    
    def get_connection(self):
        conn = sqlite3.connect(self.db_path)
        conn.row_factory = sqlite3.Row
        return conn

class PDFProcessor:
    @staticmethod
    def extract_text_from_pdf(file_path):
        text_lines = []
        logger.info(f"Starting text extraction from {file_path}")
        
        try:
            # Try pdftotext first (poppler-utils) for best layout preservation
            import subprocess
            result = subprocess.run(['pdftotext', '-layout', file_path, '-'], 
                                  capture_output=True, text=True, timeout=30)
            
            if result.returncode == 0 and result.stdout.strip():
                logger.info("Using pdftotext with layout option")
                text_lines = result.stdout.split('\n')
            else:
                raise Exception("pdftotext failed or no output")
                
        except Exception as e:
            logger.warning(f"pdftotext failed: {str(e)}, trying PyPDF2")
            
            try:
                # Fallback to PyPDF2 with layout preservation
                with open(file_path, 'rb') as file:
                    pdf_reader = PyPDF2.PdfReader(file)
                    logger.info(f"PDF has {len(pdf_reader.pages)} pages")
                    
                    for i, page in enumerate(pdf_reader.pages):
                        # Extract text with layout mode if available
                        try:
                            text = page.extract_text(extraction_mode="layout", layout_mode_space_vertically=False)
                        except:
                            text = page.extract_text()
                        
                        if text and text.strip():
                            page_lines = text.split('\n')
                            text_lines.extend(page_lines)
                            logger.debug(f"Extracted {len(page_lines)} lines from page {i+1}")
                    
                    if not text_lines:
                        logger.warning("PyPDF2 extraction yielded no text, falling back to OCR")
                        text_lines = PDFProcessor.ocr_pdf(file_path)
                        
            except Exception as e2:
                logger.error(f"PyPDF2 extraction failed: {str(e2)}, falling back to OCR")
                text_lines = PDFProcessor.ocr_pdf(file_path)
        
        # Keep lines with their formatting - preserve spacing for columnar data
        clean_lines = []
        for line in text_lines:
            # Keep all lines including those with just spaces (for table alignment)
            if line is not None:
                clean_lines.append(line.rstrip())  # Only strip right side
        
        logger.info(f"Final extraction: {len(clean_lines)} lines with layout preserved")
        return clean_lines
    
    @staticmethod
    def extract_coordinate_data(file_path):
        """Extract layout data for column selection using pdftotext -layout"""
        logger.info(f"Extracting layout data from {file_path}")
        
        try:
            import subprocess
            result = subprocess.run(['pdftotext', '-layout', file_path, '-'], 
                                  capture_output=True, text=True, timeout=30)
            
            if result.returncode == 0 and result.stdout.strip():
                # Split into lines and preserve the layout structure
                lines = result.stdout.split('\n')
                layout_data = []
                
                for line_num, line in enumerate(lines):
                    if line.strip():  # Skip empty lines
                        layout_data.append({
                            'line_number': line_num + 1,
                            'text': line,
                            'length': len(line)
                        })
                
                logger.info(f"Extracted {len(layout_data)} lines with layout preserved")
                return layout_data
                
        except Exception as e:
            logger.error(f"Layout extraction failed: {str(e)}")
            return []
    
    @staticmethod
    def get_raw_html_for_debug(file_path):
        """Get raw layout text for debugging purposes"""
        try:
            import subprocess
            result = subprocess.run(['pdftotext', '-layout', file_path, '-'], 
                                  capture_output=True, text=True, timeout=30)
            return result.stdout if result.returncode == 0 else ""
        except Exception as e:
            logger.error(f"Raw layout extraction failed: {str(e)}")
            return ""
    
    @staticmethod
    def ocr_pdf(file_path):
        text_lines = []
        try:
            images = convert_from_path(file_path)
            for image in images:
                text = pytesseract.image_to_string(image)
                text_lines.extend(text.split('\n'))
        except Exception as e:
            print(f"OCR failed: {e}")
        
        return text_lines

db_manager = DatabaseManager()
pdf_processor = PDFProcessor()

@app.route('/')
def index():
    logger.info("Index page accessed")
    return render_template('index.html')

@app.route('/training')
def training():
    logger.info("Training page accessed")
    return render_template('training.html')

@app.route('/detection')
def detection():
    logger.info("Detection page accessed")
    return render_template('detection.html')

@app.route('/test')
def test():
    logger.info("Test page accessed")
    return render_template('test_coordinates.html')

@app.errorhandler(404)
def not_found(error):
    logger.warning(f"404 error: {request.url}")
    return jsonify({'error': 'Page not found'}), 404

@app.errorhandler(500)
def server_error(error):
    logger.error(f"500 error: {str(error)}")
    return jsonify({'error': 'Internal server error'}), 500

if __name__ == '__main__':
    import os
    if os.environ.get('FLASK_ENV') == 'development':
        logger.info("Starting Flask web application in development mode on localhost:5005")
        app.run(host='localhost', port=5005, debug=True)
    else:
        logger.info("Starting Flask web application with Waitress WSGI server on localhost:5005")
        from waitress import serve
        serve(app, host='localhost', port=5005, threads=4)