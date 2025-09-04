-- Suppliers/Customers table
CREATE TABLE IF NOT EXISTS suppliers (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Document mappings table
CREATE TABLE IF NOT EXISTS mappings (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    supplier_id INTEGER NOT NULL,
    mapping_name TEXT NOT NULL,
    version INTEGER NOT NULL DEFAULT 1,
    total_line_identifier TEXT,
    price_column_index INTEGER,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (supplier_id) REFERENCES suppliers (id),
    UNIQUE(supplier_id, mapping_name, version)
);

-- Mapping lines table
CREATE TABLE IF NOT EXISTS mapping_lines (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    mapping_id INTEGER NOT NULL,
    line_number INTEGER NOT NULL,
    gl_code TEXT NOT NULL,
    line_text TEXT,
    extracted_value REAL,
    FOREIGN KEY (mapping_id) REFERENCES mappings (id)
);

-- Processed documents table
CREATE TABLE IF NOT EXISTS processed_documents (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    filename TEXT NOT NULL,
    supplier_id INTEGER NOT NULL,
    mapping_id INTEGER,
    balance_status TEXT CHECK(balance_status IN ('balanced', 'unbalanced')),
    apv TEXT,
    notes TEXT,
    processed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (supplier_id) REFERENCES suppliers (id),
    FOREIGN KEY (mapping_id) REFERENCES mappings (id)
);

-- Document summary lines table
CREATE TABLE IF NOT EXISTS document_summaries (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    document_id INTEGER NOT NULL,
    gl_code TEXT NOT NULL,
    value REAL NOT NULL,
    line_reference TEXT,
    FOREIGN KEY (document_id) REFERENCES processed_documents (id)
);

-- GL codes table for type-ahead
CREATE TABLE IF NOT EXISTS gl_codes (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    code TEXT NOT NULL UNIQUE,
    usage_count INTEGER DEFAULT 1,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    last_used_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- PDF coordinate data table (stores coordinate data with filename as key)
CREATE TABLE IF NOT EXISTS pdf_coordinates (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    filename TEXT NOT NULL UNIQUE,
    coordinate_data TEXT NOT NULL, -- JSON string of coordinate array
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);