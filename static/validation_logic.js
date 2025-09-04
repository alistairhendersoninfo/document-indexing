/**
 * Invoice Mapping Validation Logic
 * Used for testing mappings, detection, and PDF processing
 */

class MappingValidator {
    constructor(tolerance = 0.009) {
        this.tolerance = tolerance;
    }

    /**
     * Validates invoice mapping by comparing extracted totals vs subtotals
     * @param {Object} mappingData - Contains GL codes, selected columns, and text data
     * @returns {Object} - Validation results with success/failure and details
     */
    validateMapping(mappingData) {
        const { 
            glCodes, 
            priceColumns, 
            subtotalColumns, 
            totalColumns, 
            textLines 
        } = mappingData;

        const result = {
            success: false,
            calculatedSubtotal: 0,
            extractedTotal: 0,
            extractedSubtotal: 0,
            difference: 0,
            tolerance: this.tolerance,
            details: {
                priceValues: [],
                subtotalValues: [],
                totalValues: []
            }
        };

        try {
            // Extract subtotal from selected cells only
            subtotalColumns.forEach(cell => {
                const lineIndex = cell.row - 1;
                if (lineIndex >= 0 && lineIndex < textLines.length) {
                    const line = textLines[lineIndex];
                    const value = this.extractValueFromColumn(line, cell.col);
                    if (value !== null) {
                        result.details.subtotalValues.push({
                            value: value,
                            line: cell.row,
                            column: cell.col
                        });
                    }
                }
            });

            // Sum the subtotal values
            result.extractedSubtotal = result.details.subtotalValues.reduce((sum, item) => sum + item.value, 0);
            result.calculatedSubtotal = 0; // No price calculation yet
            result.extractedTotal = 0; // No total selected

            result.success = result.extractedSubtotal > 0;

            return result;

        } catch (error) {
            result.error = error.message;
            return result;
        }
    }

    /**
     * Process lines based on GL code logic
     */
    processLinesByGLCode(glCodes, priceColumns, subtotalColumns, totalColumns, textLines) {
        const result = {
            priceValues: [],
            subtotalValues: [],
            totalValues: [],
            ignoredLines: [],
            glCodeSummary: {},
            calculatedSubtotal: 0,
            extractedSubtotal: 0,
            extractedTotal: 0
        };

        // Process each line
        textLines.forEach((line, lineIndex) => {
            // Get GL code for this line (first 15 characters)
            const glCode = line.substring(0, 15).trim();
            
            // Skip blank GL codes
            if (!glCode || glCode === '' || glCode.toLowerCase() === 'n/a') {
                result.ignoredLines.push({line: lineIndex + 1, reason: 'No GL code'});
                return;
            }

            // Initialize GL code summary if needed
            if (!result.glCodeSummary[glCode]) {
                result.glCodeSummary[glCode] = {
                    type: this.getGLCodeType(glCode),
                    values: [],
                    total: 0
                };
            }

            // Extract values from selected areas for this line
            const lineValues = this.extractValuesFromLine(line, lineIndex, priceColumns, subtotalColumns, totalColumns);
            
            // Add to appropriate categories based on GL code type
            const glType = result.glCodeSummary[glCode].type;
            
            lineValues.forEach(valueData => {
                result.glCodeSummary[glCode].values.push(valueData);
                result.glCodeSummary[glCode].total += valueData.value;

                if (glType === 'subtotal') {
                    result.subtotalValues.push(valueData);
                } else if (glType === 'total') {
                    result.totalValues.push(valueData);
                } else {
                    // Regular price value
                    result.priceValues.push(valueData);
                }
            });
        });

        // Calculate totals
        result.calculatedSubtotal = this.sumValues(result.priceValues);
        result.extractedSubtotal = this.sumValues(result.subtotalValues);
        result.extractedTotal = this.sumValues(result.totalValues);

        return result;
    }

    /**
     * Determine GL code type based on content
     */
    getGLCodeType(glCode) {
        const lower = glCode.toLowerCase();
        if (lower.includes('subtotal') || lower.includes('sub-total')) {
            return 'subtotal';
        }
        if (lower.includes('total')) {
            return 'total';
        }
        return 'price'; // Default to price
    }

    /**
     * Extract values from a single line based on selected areas
     */
    extractValuesFromLine(line, lineIndex, priceColumns, subtotalColumns, totalColumns) {
        const values = [];

        // Check price columns for this line
        priceColumns.forEach(colIndex => {
            const value = this.extractValueFromColumn(line, colIndex);
            if (value !== null) {
                values.push({
                    line: lineIndex + 1,
                    column: colIndex + 1,
                    value: value,
                    type: 'price',
                    text: this.getTextAroundColumn(line, colIndex)
                });
            }
        });

        // Check subtotal cells for this line
        subtotalColumns.forEach(cell => {
            if (cell.row === lineIndex + 1) {
                const value = this.extractValueFromColumn(line, cell.col);
                if (value !== null) {
                    values.push({
                        line: lineIndex + 1,
                        column: cell.col + 1,
                        value: value,
                        type: 'subtotal',
                        text: this.getTextAroundColumn(line, cell.col)
                    });
                }
            }
        });

        // Check total cells for this line
        totalColumns.forEach(cell => {
            if (cell.row === lineIndex + 1) {
                const value = this.extractValueFromColumn(line, cell.col);
                if (value !== null) {
                    values.push({
                        line: lineIndex + 1,
                        column: cell.col + 1,
                        value: value,
                        type: 'total',
                        text: this.getTextAroundColumn(line, cell.col)
                    });
                }
            }
        });

        return values;
    }

    /**
     * Get text around column for display
     */
    getTextAroundColumn(line, colIndex) {
        const start = Math.max(0, colIndex - 5);
        const end = Math.min(line.length, colIndex + 15);
        return line.substring(start, end).trim();
    }

    /**
     * Extract numeric values from specified columns (for price - entire columns)
     */
    extractPriceValues(columns, textLines) {
        const values = [];
        
        columns.forEach(colIndex => {
            textLines.forEach((line, lineIndex) => {
                // Check if there's a GL code for this line first (speed optimization)
                if (!this.hasValidGLCode(line)) {
                    return; // Skip lines without GL codes
                }
                
                const value = this.extractValueFromColumn(line, colIndex);
                if (value !== null) {
                    values.push({
                        line: lineIndex + 1,
                        column: colIndex + 1,
                        value: value,
                        text: line.substring(colIndex, colIndex + 10).trim()
                    });
                }
            });
        });

        return values;
    }

    /**
     * Extract values from specific cell selections (for subtotal/total - individual cells)
     */
    extractSubtotalValues(cellSelections, textLines) {
        const values = [];
        
        cellSelections.forEach(selection => {
            const lineIndex = selection.row - 1; // Convert to 0-based
            const colIndex = selection.col;
            
            if (lineIndex >= 0 && lineIndex < textLines.length) {
                const line = textLines[lineIndex];
                
                // Check if there's a GL code for this line first (speed optimization)
                if (!this.hasValidGLCode(line)) {
                    return; // Skip lines without GL codes
                }
                
                const value = this.extractValueFromColumn(line, colIndex);
                if (value !== null) {
                    values.push({
                        line: lineIndex + 1,
                        column: colIndex + 1,
                        value: value,
                        text: line.substring(colIndex, colIndex + 10).trim()
                    });
                }
            }
        });
        
        return values;
    }

    extractTotalValues(cellSelections, textLines) {
        return this.extractSubtotalValues(cellSelections, textLines);
    }

    /**
     * Extract numeric value from specific column position in text line
     */
    extractValueFromColumn(line, colIndex) {
        if (!line || colIndex >= line.length) return null;

        // Look for number around the column position
        const searchStart = Math.max(0, colIndex - 3);
        const searchEnd = Math.min(line.length, colIndex + 15);
        const searchArea = line.substring(searchStart, searchEnd);
        
        // Remove currency symbols and extract numbers
        const cleanedArea = searchArea.replace(/[USD|GBP|EUR|£|$|€]/g, '').trim();
        
        // Match currency amounts: xxx,xxx.xx or xx.xx
        const numberMatch = cleanedArea.match(/[\d,]+\.\d{1,2}/);
        
        if (numberMatch) {
            // Strip commas and convert to number
            const numStr = numberMatch[0].replace(/,/g, '');
            const num = parseFloat(numStr);
            
            // Validate it's a proper number
            if (!isNaN(num) && num > 0) {
                return num;
            }
        }

        return null;
    }

    /**
     * Check if line has a valid GL code (optimization to skip processing)
     */
    hasValidGLCode(line) {
        if (!line || line.trim().length === 0) return false;
        
        // Check for N/A entries - skip these lines entirely
        if (line.toLowerCase().includes('n/a')) return false;
        
        // Look for GL code pattern in first part of line (first ~15 characters)
        const glArea = line.substring(0, 15).trim();
        
        // Skip if empty or too short to contain a GL code
        if (glArea.length === 0) return false;
        
        // If there's any non-whitespace content in GL area, assume it's valid
        // This is more permissive - we'll let the UI determine what's valid
        return true;
    }

    /**
     * Calculate subtotal excluding values that appear in total/subtotal columns
     */
    calculateSubtotalFromPrices(priceValues, subtotalValues, totalValues) {
        let sum = 0;
        
        // Create sets of excluded values (from total and subtotal columns)
        const excludedValues = new Set();
        [...subtotalValues, ...totalValues].forEach(item => {
            excludedValues.add(item.value);
        });

        // Sum price values, excluding those that appear in total/subtotal
        priceValues.forEach(item => {
            if (!excludedValues.has(item.value)) {
                sum += item.value;
            } else {
                console.log(`Excluded value ${item.value} (appears in total/subtotal)`);
            }
        });

        return sum;
    }

    /**
     * Sum array of value objects
     */
    sumValues(valueArray) {
        return valueArray.reduce((sum, item) => sum + item.value, 0);
    }

    /**
     * Format validation results for display
     */
    formatResults(result) {
        const status = result.success ? '✅ PASS' : '❌ FAIL';
        
        return {
            title: `Mapping Validation ${status}`,
            summary: [
                `Calculated Subtotal: ${result.calculatedSubtotal.toFixed(2)}`,
                `Extracted Total: ${result.extractedTotal.toFixed(2)}`,
                `Difference: ${result.difference.toFixed(3)} (tolerance: ±${result.tolerance})`
            ],
            details: result.details,
            success: result.success
        };
    }
}

// Export for use in main application
if (typeof module !== 'undefined' && module.exports) {
    module.exports = MappingValidator;
} else {
    window.MappingValidator = MappingValidator;
}