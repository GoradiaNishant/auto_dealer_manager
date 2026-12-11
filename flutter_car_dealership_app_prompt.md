# Flutter Car Dealership App (Quotation + Available Stock) — Developer Prompt

Act as an expert Flutter developer and software architect. Write the complete, production-ready code for a **Car Dealership Sales & Stock** mobile application using the **BLoC (Business Logic Component) pattern** (`flutter_bloc` + `equatable`) for state management.

Follow clean, modular architecture and implement both bottom-navigation modules (**Quotation** and **Available Stock**) with full local SQLite persistence, PDF parsing, PDF/Image generation, and WhatsApp sharing.

---

## 1. Navigation & Architecture

### Bottom Navigation Bar (`MainShellScreen`)
Implement a persistent `NavigationBar` (Material 3) with two tabs (preserving tab state via `IndexedStack`):
1. **Quotation** (`Icons.request_quote`) — Car Price Quotation calculator, history, and PDF/Image WhatsApp sharing.
2. **Available Stock** (`Icons.directions_car`) — Dealership stock PDF importer (`syncfusion_flutter_pdf`) and 3-level drill-down inventory browser.

### Folder Structure
```text
lib/
├── main.dart
├── models/
│   ├── car_quotation.dart
│   ├── stock_item.dart
│   └── stock_hierarchy.dart
├── bloc/
│   ├── quotation_form/
│   │   ├── quotation_form_bloc.dart
│   │   ├── quotation_form_event.dart
│   │   └── quotation_form_state.dart
│   ├── quotation_history/
│   │   ├── quotation_history_bloc.dart
│   │   ├── quotation_history_event.dart
│   │   └── quotation_history_state.dart
│   └── stock/
│       ├── stock_bloc.dart
│       ├── stock_event.dart
│       └── stock_state.dart
├── repositories/
│   ├── quotation_repository.dart
│   └── stock_repository.dart
├── services/
│   ├── database_helper.dart
│   ├── stock_pdf_parser_service.dart
│   ├── pdf_generator_service.dart
│   └── share_service.dart
├── screens/
│   ├── main_shell_screen.dart
│   ├── quotation_form_screen.dart
│   ├── quotation_history_screen.dart
│   └── stock/
│       ├── stock_models_screen.dart
│       ├── stock_variants_screen.dart
│       └── stock_colors_detail_screen.dart
└── widgets/
    ├── quotation_preview_table.dart
    └── stock_unit_detail_card.dart
```

---

## 2. Module 1: Quotation (Keep Existing Functionality Intact)

### Data Model (`CarQuotation`)
Immutable `Equatable` class with `toMap()` and `fromMap()`:
- **Vehicle Details:** `carModel` (e.g., *EXTER HX6 Dual Cng*), `color` (e.g., *White*)
- **Pricing Breakdown:** `exShowroom`, `insurance`, `rto`, `mTax`, `accessories`, `sot`, `extendedWarranty`, `tcsPercentage` (calculates `tcsAmount = exShowroom * (tcsPercentage / 100)`)
- **Deductions:** `discount`
- **Metadata:** `id`, `createdAt`

### BLoCs (`QuotationFormBloc` & `QuotationHistoryBloc`)
- Real-time calculation inside `QuotationFormBloc`:
  - `onRoadPrice = exShowroom + insurance + rto + mTax + accessories + sot + extendedWarranty + tcsAmount`
  - `finalPrice = (onRoadPrice - discount).clamp(0, double.infinity)`
- **Save & Finalize:** Validates `carModel` and `exShowroom`, saves automatically to SQLite (`quotations` table), refreshes `QuotationHistoryBloc`, and opens a bottom sheet to share as **PDF** (`pdf` package) or **PNG Image** (`RepaintBoundary`) directly to **WhatsApp** via `share_plus`.
- **Quotation Table Styling:** Yellow header (`#FFFF00`) for Model, White sub-header for Color, bordered 2-column line items, Amber/Orange (`#FFA500`) On-Road Price row, White Discount row, Yellow-Green (`#9ACD32`) Final Price row.

---

## 3. Module 2: Available Stock (PDF Table Parser & Drill-Down Hierarchy)

### A. Stock Data Model (`StockItem`)
Create an immutable `StockItem` model (extending `Equatable`) representing one row of the stock sheet, with `toMap()` and `fromMap()` for SQLite (`stock_items` table):
- `srNo` (`String`) — `Sr. NO.`
- `model` (`String`) — `MODEL` (normalized uppercase & trimmed)
- `variant` (`String`) — `VARIANT` (normalized trimmed)
- `color` (`String`) — `COLOUR` (normalized trimmed)
- `custName` (`String`) — `Cust Name`
- `scName` (`String`) — `SC Name`
- `tlName` (`String`) — `TL Name`
- `location` (`String`) — `Location`
- `stockMatchDate` (`String`) — `Stock Match Date`
- `stockMatchAgeing` (`String`) — `Stock Match Ageing`
- `status` (`String`) — `STATUS`
- `stockAgeing` (`String`) — `Stock Ageing`
- `locationNewTrim` (`String`) — `Location New Trim`

### B. PDF Table Extraction Service (`StockPdfParserService` using `syncfusion_flutter_pdf`)
1. Use `file_picker` (`allowedExtensions: ['pdf']`) so the user can upload a fresh stock PDF regularly from the **Available Stock** tab.
2. Load the file bytes into `PdfDocument(inputBytes: bytes)` from `syncfusion_flutter_pdf`.
3. Use `PdfTextExtractor(document).extractTextLines()` across all pages to capture each `TextLine` with its `bounds` (`Rect`).
4. **Coordinate-Based Table Generalization:**
   - Detect header columns by matching the 13 expected column headers (`Sr. NO.`, `MODEL`, `VARIANT`, `COLOUR`, `Cust Name`, `SC Name`, `TL Name`, `Location`, `Stock Match Date`, `Stock Match Ageing`, `STATUS`, `Stock Ageing`, `Location New Trim`) and recording their horizontal `X`-range boundaries.
   - Group lines on each page by vertical `Y`-coordinate proximity (within a small threshold, e.g., `4.0` points) into logical table rows.
   - Assign each cell text to its corresponding column based on horizontal `X` overlap with the detected column boundaries (gracefully handling blank cells such as empty `Cust Name` or `Stock Match Date`).
   - Filter out repeated page headers, page footers, and non-data rows (verify `srNo` parses as an integer and `model` is non-empty).
5. Replace the previous dataset in SQLite (`stock_items` table) inside a single transaction and store the `lastUpdated` timestamp in `SharedPreferences` or a metadata table.

### C. Hierarchical Grouping (`StockHierarchy`)
Transform the flat `List<StockItem>` into a clean 3-level drill-down structure:
- **Level 1 (`ModelGroup`):** `modelName`, `totalCount`, `availableCount` (where status indicates unallocated/free stock, e.g., empty `custName` or `status` != allotted), and `List<VariantGroup> variants`.
- **Level 2 (`VariantGroup`):** `variantName`, `totalCount`, `availableCount`, and `List<ColorGroup> colors`.
- **Level 3 (`ColorGroup`):** `colorName`, `totalCount`, `availableCount`, and `List<StockItem> units` (sorted by `stockAgeing` descending so oldest stock appears first).

### D. Stock State Management (`StockBloc`)
- **Events:**
  - `LoadStockFromDbEvent` (Loads saved stock on app startup)
  - `UploadStockPdfEvent` (Opens file picker, parses PDF via `StockPdfParserService`, saves to SQLite, and updates state)
  - `SearchStockEvent(String query)` (Filters across Model, Variant, Color, Customer, or Location)
  - `ClearStockEvent`
- **States:**
  - `StockInitial`, `StockLoading(String? message)`, `StockLoaded(List<ModelGroup> models, DateTime? lastUpdated, int totalUnits)`, `StockError(String message)`.

### E. Stock UI Flow (3-Step Drill-Down)
1. **Screen 1 — Models List (`StockModelsScreen`):**
   - AppBar with **"Upload PDF"** action button, search bar, and banner showing total stock count & last PDF upload timestamp.
   - Clean list/grid of **Car Models** showing Model Name, total units badge, and free/available units badge.
2. **Screen 2 — Model Variants List (`StockVariantsScreen`):**
   - Tapping a Model opens all **Variants** under that model, each displaying Variant Name, total count, and available count.
3. **Screen 3 — Variant Colors & Full Unit Details (`StockColorsDetailScreen`):**
   - Tapping a Variant displays all **Colors** for that variant (as expandable cards or selectable color chips/sections).
   - Under each **Color**, render every unit (`StockUnitDetailCard`) showing all remaining columns in a structured, scannable layout:
     - **Header:** `Sr. NO.` badge + `STATUS` pill badge (Green for Available/Free, Orange/Red for Allotted/Matched) + `Stock Ageing` days badge.
     - **Customer & Sales Team:** `Cust Name`, `SC Name`, `TL Name`.
     - **Match & Location Details:** `Location`, `Location New Trim`, `Stock Match Date`, `Stock Match Ageing`.
   - Include a quick **"Create Quotation"** button on each color/unit card that pre-fills `carModel` (`"$model $variant"`) and `color` directly into the **Quotation** tab.

---

## 4. Deliverables Required
1. Complete `pubspec.yaml` with exact dependencies:
   - `flutter_bloc`, `equatable`, `sqflite`, `path`, `path_provider`, `shared_preferences`, `intl`
   - `syncfusion_flutter_pdf`, `file_picker`
   - `pdf`, `share_plus`
2. Full, compilable, production-ready Dart code for every file in the project structure—no placeholders, stub functions, or `// TODO` comments.
3. Proper error handling for malformed/password-protected PDFs, empty states with upload prompts, and responsive Material 3 styling.