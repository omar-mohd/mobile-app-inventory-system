# ⚡ Aura Core — Sales & Inventory Terminal

A secure, full-stack inventory management system and financial cockpit tailored for retail and construction hardware operations.

---

## 🌟 Key Features

* **Role-Based Access Control (RBAC)**:
  * 👑 **Manager View**: Total visibility into unit cost prices, gross profit, sales velocity, overhead expenses, VAT management, price editing, and audit history.
  * 👷 **Staff View**: Clean, distraction-free Point-of-Sale (POS) terminal strictly for executing counter transactions.
* **Atomic Concurrency Protection**:
  * Powered by SQLite `BEGIN IMMEDIATE` transactions to prevent race conditions or negative inventory overselling.
* **Automated CSV Batch Ingestion**:
  * Upload hundreds of sales in seconds via Pandas. Corrupt rows or low-stock orders are quarantined into a transparent error report.
* **Store Overhead & Net Margin Engine**:
  * Log rent, utilities (water/light), and payroll to calculate true Net Profit in real time alongside Gross Revenue.
* **Immutable Audit Trail**:
  * Every price shift, stock restock, and overhead charge is permanently ledgered with the operator's email and timestamp.

---

## 🚀 Quickstart Guide

### 1. Prerequisites
* Python 3.10+
* Flutter SDK (3.x+)
* Google Chrome (for Flutter Web)

### 2. Backend Setup
```bash
# Navigate to backend
cd backend

# Install dependencies
pip install fastapi uvicorn pandas pydantic firebase-admin

# Place your firebase_credentials.json inside this backend folder

# Start the server
python -m uvicorn main:app --reload --port 8000



3. Frontend Setup

# Return to project root
cd ..

# Get Flutter packages
flutter pub get

# Launch on Chrome
flutter run -d chrome



Database Schema Highlights

products: Stores SKU, title, cost, price, live stock, reorder threshold, and VAT %.

sales: Records unit price, quantity, gross revenue, and profit per transaction.

expenses: Categorizes store overhead (Rent, Payroll, Utilities, Maintenance).

inventory_logs: Append-only audit table logging previous vs. new stock, price shifts, and operator ID.

