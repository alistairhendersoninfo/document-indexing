# PDF Invoice Processing Application - Working State

## Currently Working Features ✅

### Column Selection System
- **Price Button**: Blue → Red → Green → Blue workflow working correctly
- **Subtotal Button**: Blue → Red → Green → Blue workflow working correctly  
- **Total Button**: Blue → Red → Green → Blue workflow working correctly
- **View Button**: Toggle to show/hide all selections working correctly
- **Button Colors**: Proper color cycling and text display working

### Highlighting System
- **Price Highlighting**: Click/drag entire columns, orange highlights working
- **Subtotal Highlighting**: Click/drag individual cells, green highlights working
- **Total Highlighting**: Click/drag individual cells, red highlights working
- **Drag Selection**: Working for both column and cell selections

### UI Controls
- **Table View Toggle**: Working correctly (Table On/Table Off)
- **Grid Toggle**: Working correctly (Grid On/Grid Off) - shows/hides red grid lines
- **Synchronized Scrolling**: Working between GL codes and text
- **File Upload**: PDF processing and display working

### Display
- **Top Status Display**: Shows selected price columns and cell counts correctly
- **Grid Overlay**: 7.2px cells for precise clicking working
- **PDF Text Layout**: Character-level precision working


## Architecture

### Files
- **templates/training.html**: Main UI with working highlighting system
- **static/validation_logic.js**: Summary validation logic (in progress)
- **Flask dual-server**: Web App (5005) + API (5006) working
- **SQLite database**: Suppliers, mappings, GL codes working

### Production Scripts
- **start_production.sh**: Working
- **stop_production.sh**: Working  
- **restart_production.sh**: Working

## DO NOT MODIFY ⚠️

**These systems are working and should NOT be touched:**
- Column selection button workflows
- Highlighting and drag functionality  
- UI toggle buttons
- Synchronized scrolling
- File upload and PDF processing
- Any code in `templates/training.html` related to UI interactions

**Only modify**: `static/validation_logic.js` for summary calculations