from flask import Flask, request, jsonify, send_file
from flask_cors import CORS
import sqlite3
import json
import logging
from datetime import datetime
from app import DatabaseManager, PDFProcessor
import os
from werkzeug.utils import secure_filename

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s',
    handlers=[
        logging.StreamHandler(),
        logging.FileHandler(f'logs/api_{datetime.now().strftime("%Y%m%d_%H%M%S")}.log')
    ]
)
logger = logging.getLogger(__name__)

api = Flask(__name__)
CORS(api)

db_manager = DatabaseManager()
pdf_processor = PDFProcessor()

@api.route('/api/suppliers', methods=['GET'])
def get_suppliers():
    logger.info("Getting all suppliers")
    try:
        conn = db_manager.get_connection()
        suppliers = conn.execute('SELECT * FROM suppliers ORDER BY name').fetchall()
        conn.close()
        logger.info(f"Retrieved {len(suppliers)} suppliers")
        return jsonify([dict(s) for s in suppliers])
    except Exception as e:
        logger.error(f"Error getting suppliers: {str(e)}")
        return jsonify({'error': 'Failed to retrieve suppliers'}), 500

@api.route('/api/suppliers', methods=['POST'])
def create_supplier():
    data = request.json
    conn = db_manager.get_connection()
    cursor = conn.execute('INSERT INTO suppliers (name) VALUES (?)', (data['name'],))
    supplier_id = cursor.lastrowid
    conn.commit()
    conn.close()
    return jsonify({'id': supplier_id, 'name': data['name']})

@api.route('/api/suppliers/search/<query>')
def search_suppliers(query):
    conn = db_manager.get_connection()
    suppliers = conn.execute(
        'SELECT * FROM suppliers WHERE name LIKE ? ORDER BY name LIMIT 10',
        (f'%{query}%',)
    ).fetchall()
    conn.close()
    return jsonify([dict(s) for s in suppliers])

@api.route('/api/coordinates/<filename>')
def get_coordinate_data(filename):
    """Retrieve stored layout data for a PDF file by filename"""
    logger.info(f"Retrieving layout data for {filename}")
    
    conn = db_manager.get_connection()
    try:
        result = conn.execute(
            'SELECT coordinate_data FROM pdf_coordinates WHERE filename = ?',
            (filename,)
        ).fetchone()
        
        if result:
            layout_data = json.loads(result['coordinate_data'])
            logger.info(f"Found layout data for {filename}: {len(layout_data)} lines")
            return jsonify({'layout_data': layout_data})
        else:
            logger.warning(f"No layout data found for {filename}")
            return jsonify({'error': 'Layout data not found'}), 404
            
    except Exception as e:
        logger.error(f"Error retrieving layout data for {filename}: {str(e)}")
        return jsonify({'error': str(e)}), 500
    finally:
        conn.close()

@api.route('/api/upload', methods=['POST'])
def upload_pdf():
    logger.info("PDF upload request received")
    
    if 'file' not in request.files:
        logger.warning("No file in upload request")
        return jsonify({'error': 'No file provided'}), 400
    
    file = request.files['file']
    if file.filename == '' or not file.filename.endswith('.pdf'):
        logger.warning(f"Invalid file uploaded: {file.filename}")
        return jsonify({'error': 'Invalid file'}), 400
    
    filename = secure_filename(file.filename)
    file_path = os.path.join('uploads', filename)
    
    try:
        file.save(file_path)
        logger.info(f"File saved: {filename}")
        
        text_lines = pdf_processor.extract_text_from_pdf(file_path)
        logger.info(f"Extracted {len(text_lines)} lines from {filename}")
        
        # Also extract layout data for column selection 
        layout_data = pdf_processor.extract_coordinate_data(file_path)
        
        # Also get raw layout for debugging
        raw_layout = pdf_processor.get_raw_html_for_debug(file_path)
        
        # Store layout data in database with filename as key
        conn = db_manager.get_connection()
        try:
            # Use INSERT OR REPLACE to handle duplicate filenames
            conn.execute(
                'INSERT OR REPLACE INTO pdf_coordinates (filename, coordinate_data) VALUES (?, ?)',
                (filename, json.dumps(layout_data))
            )
            conn.commit()
            logger.info(f"Layout data stored for {filename}")
        except Exception as db_error:
            logger.error(f"Failed to store layout data for {filename}: {str(db_error)}")
        finally:
            conn.close()
        
        return jsonify({
            'filename': filename,
            'text_lines': text_lines,
            'line_count': len(text_lines),
            'layout_data': layout_data,
            'raw_layout': raw_layout
        })
    except Exception as e:
        logger.error(f"Error processing PDF {filename}: {str(e)}")
        return jsonify({'error': str(e)}), 500

@api.route('/api/mappings', methods=['POST'])
def save_mapping():
    data = request.json
    conn = db_manager.get_connection()
    
    # Check if mapping exists
    existing = conn.execute(
        'SELECT version FROM mappings WHERE supplier_id = ? AND mapping_name = ? ORDER BY version DESC LIMIT 1',
        (data['supplier_id'], data['mapping_name'])
    ).fetchone()
    
    new_version = (existing['version'] + 1) if existing else 1
    
    # Create new mapping version
    cursor = conn.execute(
        'INSERT INTO mappings (supplier_id, mapping_name, version, total_line_identifier, price_column_index) VALUES (?, ?, ?, ?, ?)',
        (data['supplier_id'], data['mapping_name'], new_version, data.get('total_line_identifier'), data.get('price_column_index'))
    )
    mapping_id = cursor.lastrowid
    
    # Save mapping lines
    for line in data['lines']:
        conn.execute(
            'INSERT INTO mapping_lines (mapping_id, line_number, gl_code, line_text, extracted_value) VALUES (?, ?, ?, ?, ?)',
            (mapping_id, line['line_number'], line['gl_code'], line.get('line_text'), line.get('extracted_value'))
        )
    
    conn.commit()
    conn.close()
    
    return jsonify({'mapping_id': mapping_id, 'version': new_version})

@api.route('/api/mappings/<int:supplier_id>')
def get_mappings(supplier_id):
    conn = db_manager.get_connection()
    mappings = conn.execute(
        'SELECT DISTINCT mapping_name, MAX(version) as latest_version FROM mappings WHERE supplier_id = ? GROUP BY mapping_name',
        (supplier_id,)
    ).fetchall()
    conn.close()
    return jsonify([dict(m) for m in mappings])

@api.route('/api/process', methods=['POST'])
def process_document():
    logger.info("Document processing request received")
    data = request.json
    filename = data['filename']
    supplier_id = data['supplier_id']
    mapping_name = data['mapping_name']
    apv = data.get('apv', '')
    notes = data.get('notes', '')
    
    conn = db_manager.get_connection()
    
    # Extract text from PDF first
    file_path = os.path.join('uploads', filename)
    text_lines = pdf_processor.extract_text_from_pdf(file_path)
    
    # Try mappings starting from latest version
    mappings = conn.execute(
        'SELECT * FROM mappings WHERE supplier_id = ? AND mapping_name = ? ORDER BY version DESC',
        (supplier_id, mapping_name)
    ).fetchall()
    
    result = None
    mapping_used = None
    
    for mapping in mappings:
        result = apply_mapping(mapping['id'], text_lines, conn)
        if result['balance_status'] == 'balanced':
            mapping_used = mapping
            break
        mapping_used = mapping  # Keep last mapping if none balance
    
    if not mapping_used:
        conn.close()
        return jsonify({'error': 'No mappings found'}), 404
    
    # Save processed document
    cursor = conn.execute(
        'INSERT INTO processed_documents (filename, supplier_id, mapping_id, balance_status, apv, notes) VALUES (?, ?, ?, ?, ?, ?)',
        (filename, supplier_id, mapping_used['id'], result['balance_status'], apv, notes)
    )
    document_id = cursor.lastrowid
    
    # Save summary lines
    for item in result['summary']:
        conn.execute(
            'INSERT INTO document_summaries (document_id, gl_code, value, line_reference) VALUES (?, ?, ?, ?)',
            (document_id, item['gl_code'], item['value'], item['line_reference'])
        )
    
    conn.commit()
    conn.close()
    
    return jsonify({
        'document_id': document_id,
        'balance_status': result['balance_status'],
        'summary': result['summary'],
        'total_calculated': result['total_calculated'],
        'total_expected': result['total_expected'],
        'mapping_version_used': mapping_used['version'],
        'text_lines': text_lines
    })

@api.route('/api/download/<int:document_id>')
def download_annotated_pdf(document_id):
    conn = db_manager.get_connection()
    doc = conn.execute('SELECT * FROM processed_documents WHERE id = ?', (document_id,)).fetchone()
    summaries = conn.execute('SELECT * FROM document_summaries WHERE document_id = ?', (document_id,)).fetchall()
    conn.close()
    
    if not doc:
        return jsonify({'error': 'Document not found'}), 404
    
    annotated_path = create_annotated_pdf(doc, summaries)
    return send_file(annotated_path, as_attachment=True, download_name=f"annotated_{doc['filename']}")

def apply_mapping(mapping_id, text_lines, conn):
    mapping_lines = conn.execute(
        'SELECT * FROM mapping_lines WHERE mapping_id = ?', (mapping_id,)
    ).fetchall()
    
    mapping = conn.execute('SELECT * FROM mappings WHERE id = ?', (mapping_id,)).fetchone()
    
    summary = []
    total_calculated = 0
    
    for line in mapping_lines:
        gl_code = line['gl_code']
        if gl_code == 'total':
            continue
            
        # Find matching line and extract value
        value = extract_value_from_line(text_lines, line, mapping['price_column_index'])
        if value:
            summary.append({
                'gl_code': gl_code,
                'value': value,
                'line_reference': f"Line {line['line_number']}"
            })
            total_calculated += value
    
    # Get expected total
    total_line = next((l for l in mapping_lines if l['gl_code'] == 'total'), None)
    total_expected = extract_value_from_line(text_lines, total_line, mapping['price_column_index']) if total_line else 0
    
    balance_status = 'balanced' if abs(total_calculated - total_expected) < 0.01 else 'unbalanced'
    
    return {
        'summary': summary,
        'total_calculated': total_calculated,
        'total_expected': total_expected,
        'balance_status': balance_status
    }

def extract_value_from_line(text_lines, mapping_line, price_column_x_position):
    if mapping_line['line_number'] > len(text_lines):
        return 0
    
    # If we have a coordinate-based column selection, use coordinate extraction
    if price_column_x_position and price_column_x_position > 0:
        return extract_value_by_coordinates(mapping_line, price_column_x_position)
    
    # Fallback to old method for backward compatibility
    line_text = text_lines[mapping_line['line_number'] - 1]
    parts = line_text.split()
    if price_column_x_position and price_column_x_position < len(parts):
        try:
            value_str = parts[price_column_x_position].replace('$', '').replace(',', '').replace('£', '')
            return float(value_str)
        except ValueError:
            return 0
    return 0

def extract_value_by_coordinates(mapping_line, target_x_position):
    """Extract value from PDF using coordinate-based column selection"""
    try:
        # Get the original filename to extract coordinates
        # This requires access to the original PDF file
        # For now, we'll store extracted values in mapping_line['extracted_value']
        # during training and use that for processing
        
        if mapping_line.get('extracted_value') is not None:
            return float(mapping_line['extracted_value'])
            
        logger.warning(f"No extracted value found for line {mapping_line['line_number']}")
        return 0
        
    except Exception as e:
        logger.error(f"Coordinate-based extraction failed: {str(e)}")
        return 0

def create_annotated_pdf(doc, summaries):
    from reportlab.pdfgen import canvas
    from reportlab.lib.pagesizes import letter
    
    annotated_filename = f"annotated_{doc['filename']}"
    annotated_path = os.path.join('uploads', annotated_filename)
    
    c = canvas.Canvas(annotated_path, pagesize=letter)
    
    # Add header with summary
    c.setFont("Helvetica-Bold", 14)
    c.drawString(50, 750, f"Invoice Summary - {doc['filename']}")
    
    y = 720
    c.setFont("Helvetica", 10)
    c.drawString(50, y, f"APV: {doc['apv']}")
    y -= 20
    c.drawString(50, y, f"Notes: {doc['notes']}")
    y -= 30
    
    c.setFont("Helvetica-Bold", 12)
    c.drawString(50, y, "GL Code Summary:")
    y -= 20
    
    c.setFont("Helvetica", 10)
    total = 0
    for summary in summaries:
        c.drawString(50, y, f"{summary['gl_code']}: ${summary['value']:.2f}")
        total += summary['value']
        y -= 15
    
    y -= 10
    c.setFont("Helvetica-Bold", 10)
    c.drawString(50, y, f"Total: ${total:.2f}")
    c.drawString(50, y-15, f"Status: {doc['balance_status'].upper()}")
    
    c.save()
    return annotated_path

@api.route('/api/mappings/<int:mapping_id>', methods=['PUT'])
def update_mapping(mapping_id):
    data = request.json
    conn = db_manager.get_connection()
    
    # Get current mapping to determine new version
    current_mapping = conn.execute('SELECT * FROM mappings WHERE id = ?', (mapping_id,)).fetchone()
    if not current_mapping:
        conn.close()
        return jsonify({'error': 'Mapping not found'}), 404
    
    # Create new version
    new_version = current_mapping['version'] + 1
    cursor = conn.execute(
        'INSERT INTO mappings (supplier_id, mapping_name, version, total_line_identifier, price_column_index) VALUES (?, ?, ?, ?, ?)',
        (current_mapping['supplier_id'], current_mapping['mapping_name'], new_version, 
         data.get('total_line_identifier'), data.get('price_column_index'))
    )
    new_mapping_id = cursor.lastrowid
    
    # Save updated mapping lines
    for line in data['lines']:
        conn.execute(
            'INSERT INTO mapping_lines (mapping_id, line_number, gl_code, line_text, extracted_value) VALUES (?, ?, ?, ?, ?)',
            (new_mapping_id, line['line_number'], line['gl_code'], line.get('line_text'), line.get('extracted_value'))
        )
    
    conn.commit()
    conn.close()
    
    return jsonify({'mapping_id': new_mapping_id, 'version': new_version})

@api.route('/api/mappings/<int:mapping_id>', methods=['DELETE'])
def delete_mapping(mapping_id):
    conn = db_manager.get_connection()
    
    # Delete mapping lines first
    conn.execute('DELETE FROM mapping_lines WHERE mapping_id = ?', (mapping_id,))
    
    # Delete the mapping
    conn.execute('DELETE FROM mappings WHERE id = ?', (mapping_id,))
    
    conn.commit()
    conn.close()
    
    return jsonify({'success': True})

@api.route('/api/mappings/<int:mapping_id>/details')
def get_mapping_details(mapping_id):
    conn = db_manager.get_connection()
    
    mapping = conn.execute('SELECT * FROM mappings WHERE id = ?', (mapping_id,)).fetchone()
    lines = conn.execute('SELECT * FROM mapping_lines WHERE mapping_id = ?', (mapping_id,)).fetchall()
    
    conn.close()
    
    if not mapping:
        return jsonify({'error': 'Mapping not found'}), 404
    
    return jsonify({
        'mapping': dict(mapping),
        'lines': [dict(line) for line in lines]
    })

@api.route('/api/gl-codes/save', methods=['POST'])
def save_gl_code():
    data = request.json
    code = data.get('code', '').strip().upper()
    
    logger.info(f"Saving GL code: {code}")
    
    # Validate format
    if not is_valid_gl_code(code):
        return jsonify({'error': 'Invalid GL code format'}), 400
    
    conn = db_manager.get_connection()
    
    try:
        # Try to insert new code
        conn.execute('INSERT INTO gl_codes (code) VALUES (?)', (code,))
        logger.info(f"New GL code saved: {code}")
    except sqlite3.IntegrityError:
        # Code already exists, update usage
        conn.execute(
            'UPDATE gl_codes SET usage_count = usage_count + 1, last_used_at = CURRENT_TIMESTAMP WHERE code = ?',
            (code,)
        )
        logger.debug(f"GL code usage updated: {code}")
    
    conn.commit()
    conn.close()
    
    return jsonify({'success': True})

@api.route('/api/gl-codes/search/<query>')
def search_gl_codes(query):
    query = query.strip().upper()
    
    conn = db_manager.get_connection()
    codes = conn.execute(
        'SELECT code FROM gl_codes WHERE code LIKE ? ORDER BY usage_count DESC, last_used_at DESC LIMIT 10',
        (f'{query}%',)
    ).fetchall()
    conn.close()
    
    return jsonify([row['code'] for row in codes])

def is_valid_gl_code(code):
    if code.lower() in ['subtotal', 'total']:
        return True
    
    # Check xxxx-xxxx format (4 digits, dash, 4 digits)
    import re
    pattern = r'^\d{4}-\d{4}$'
    return bool(re.match(pattern, code))

@api.errorhandler(404)
def api_not_found(error):
    logger.warning(f"API 404 error: {request.url}")
    return jsonify({'error': 'API endpoint not found'}), 404

@api.errorhandler(500)
def api_server_error(error):
    logger.error(f"API 500 error: {str(error)}")
    return jsonify({'error': 'Internal server error'}), 500

if __name__ == '__main__':
    import os
    if os.environ.get('FLASK_ENV') == 'development':
        logger.info("Starting Flask API in development mode on localhost:5006")
        api.run(host='localhost', port=5006, debug=True)
    else:
        logger.info("Starting Flask API with Waitress WSGI server on localhost:5006")
        from waitress import serve
        serve(api, host='localhost', port=5006, threads=4)