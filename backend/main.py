import os
import io
import sqlite3
from typing import Optional, List
import pandas as pd
from fastapi import FastAPI, HTTPException, Header, Depends, status, UploadFile, File
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from pydantic import BaseModel, Field
import firebase_admin
from firebase_admin import credentials, auth

app = FastAPI(title="Shop Inventory Engine")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Robust path handling for the Firebase certificate file
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
CRED_FILE = os.environ.get("GOOGLE_APPLICATION_CREDENTIALS")
if not CRED_FILE:
    CRED_FILE = os.path.join(BASE_DIR, "firebase_credentials.json")
    if not os.path.isfile(CRED_FILE):
        from glob import glob
        candidates = glob(os.path.join(BASE_DIR, "*-firebase-adminsdk-*.json"))
        if len(candidates) == 1:
            CRED_FILE = candidates[0]
        elif len(candidates) > 1:
            raise RuntimeError("Multiple Firebase keys found. Set GOOGLE_APPLICATION_CREDENTIALS.")

if not os.path.exists(CRED_FILE):
    raise FileNotFoundError(f"[FATAL] Service account key not found at: {CRED_FILE}")

# Initialize Firebase Admin explicitly
if not firebase_admin._apps:
    try:
        cred = credentials.Certificate(CRED_FILE)
        firebase_admin.initialize_app(cred)
        print(">>> [SUCCESS] Firebase Admin SDK successfully initialized.")
    except Exception as e:
        print(f">>> [FATAL ERROR] Firebase Admin failed to initialize: {e}")
        raise e
security = HTTPBearer()

def get_current_user(res: HTTPAuthorizationCredentials = Depends(security)) -> dict:
    """Verifies the Firebase JWT token sent from Flutter."""
    token = res.credentials
    try:
        decoded_token = auth.verify_id_token(token)
        email = decoded_token.get("email", "")
        role = "manager" if "manager" in email.lower() else "staff"
        return {"uid": decoded_token["uid"], "email": email, "role": role}
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Invalid or expired token: {str(e)}",
            headers={"WWW-Authenticate": "Bearer"},
        )

DB_NAME = os.path.join(BASE_DIR, "inventory.db")

def get_db_connection():
    conn = sqlite3.connect(DB_NAME)
    conn.row_factory = sqlite3.Row
    return conn

def init_extensions():
    conn = get_db_connection()
    cursor = conn.cursor()

    # 1. Base Products Table
    cursor.execute("""
    CREATE TABLE IF NOT EXISTS products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sku TEXT UNIQUE NOT NULL,
        name TEXT NOT NULL,
        cost_price REAL NOT NULL,
        selling_price REAL NOT NULL,
        current_stock INTEGER NOT NULL CHECK (current_stock >= 0),
        reorder_threshold INTEGER NOT NULL DEFAULT 5,
        vat_percent REAL NOT NULL DEFAULT 0.0
    )
    """)

    # Check if empty, then seed sample catalog
    cursor.execute("SELECT COUNT(*) as count FROM products")
    if cursor.fetchone()["count"] == 0:
        cursor.executemany("""
            INSERT INTO products (sku, name, cost_price, selling_price, current_stock, reorder_threshold, vat_percent)
            VALUES (?, ?, ?, ?, ?, ?, ?)
        """, [
            ("COF-ETH-250", "Ethiopia Yirgacheffe 250g", 8.50, 18.00, 35, 10, 5.0),
            ("COF-COL-500", "Colombia Supremo 500g", 12.00, 24.50, 4, 10, 5.0),  # Low stock
            ("MAT-UJI-050", "Ceremonial Uji Matcha 50g", 14.00, 32.00, 18, 5, 6.0),
            ("ACC-V60-001", "Hario V60 Ceramic Dripper", 16.00, 28.00, 3, 5, 8.0),   # Low stock
            ("OAT-MILK-001", "Barista Edition Oat Milk 1L", 2.20, 5.50, 48, 12, 0.0),
        ])

    # 2. Sales Table
    cursor.execute("""
    CREATE TABLE IF NOT EXISTS sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER NOT NULL,
        quantity INTEGER NOT NULL CHECK (quantity > 0),
        unit_selling_price REAL NOT NULL,
        total_revenue REAL NOT NULL,
        gross_profit REAL NOT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (product_id) REFERENCES products(id)
    )
    """)

    # 3. Expenses Table
    cursor.execute("""
    CREATE TABLE IF NOT EXISTS expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category TEXT NOT NULL,
        description TEXT NOT NULL,
        amount REAL NOT NULL CHECK (amount > 0),
        incurred_date DATE DEFAULT (DATE('now')),
        logged_by TEXT NOT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )
    """)

    # 4. Inventory Audit Logs Table
    cursor.execute("""
    CREATE TABLE IF NOT EXISTS inventory_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER,
        change_type TEXT NOT NULL,
        quantity_changed INTEGER DEFAULT 0,
        previous_stock INTEGER,
        new_stock INTEGER,
        details TEXT NOT NULL,
        performed_by TEXT NOT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (product_id) REFERENCES products(id)
    )
    """)

    conn.commit()
    conn.close()

init_extensions()

# ----------------- PYDANTIC MODELS -----------------

class SaleRequest(BaseModel):
    sku: str = Field(..., example="COF-ETH-250")
    quantity: int = Field(..., gt=0, example=2)

class RestockRequest(BaseModel):
    sku: str = Field(..., example="COF-ETH-250")
    quantity_added: int = Field(..., gt=0, example=20)
    reason: Optional[str] = Field(default="Supplier Shipment")

class CreateProductRequest(BaseModel):
    sku: str
    name: str
    cost_price: float = Field(..., gt=0)
    selling_price: float = Field(..., gt=0)
    initial_stock: int = Field(default=0, ge=0)
    reorder_threshold: int = Field(default=5, ge=0)
    vat_percent: float = Field(default=0.0, ge=0.0)

class UpdateProductRequest(BaseModel):
    name: Optional[str] = None
    cost_price: Optional[float] = Field(None, gt=0)
    selling_price: Optional[float] = Field(None, gt=0)
    vat_percent: Optional[float] = Field(None, ge=0.0)
    reorder_threshold: Optional[int] = Field(None, ge=0)

class ExpenseRequest(BaseModel):
    category: str
    description: str
    amount: float = Field(..., gt=0)

# ----------------- ENDPOINTS -----------------

@app.get("/api/products")
def get_products(current_user: dict = Depends(get_current_user)):
    conn = get_db_connection()
    cursor = conn.cursor()

    query = """
    WITH sales_velocity AS (
        SELECT 
            product_id,
            COALESCE(SUM(quantity) * 1.0 / 14, 0.0) AS daily_velocity
        FROM sales
        WHERE created_at >= datetime('now', '-14 days')
        GROUP BY product_id
    )
    SELECT 
        p.id, p.sku, p.name, p.cost_price, p.selling_price, p.current_stock, 
        p.reorder_threshold, p.vat_percent, v.daily_velocity
    FROM products p
    LEFT JOIN sales_velocity v ON p.id = v.product_id
    """
    rows = cursor.fetchall() if cursor.execute(query) else []
    conn.close()

    result = []
    is_manager = (current_user["role"] == "manager")

    for row in rows:
        daily_velocity = row["daily_velocity"] or 0.0
        days_str = f"{round(row['current_stock'] / daily_velocity, 1)} days" if daily_velocity > 0 else "No recent sales"

        item = {
            "id": row["id"],
            "sku": row["sku"],
            "name": row["name"],
            "selling_price": row["selling_price"],
            "current_stock": row["current_stock"],
            "reorder_threshold": row["reorder_threshold"],
            "vat_percent": row["vat_percent"],
        }

        if is_manager:
            item["cost_price"] = row["cost_price"]
            item["days_remaining"] = days_str
        else:
            item["cost_price"] = None
            item["days_remaining"] = None

        result.append(item)

    return result

@app.post("/api/products", status_code=status.HTTP_201_CREATED)
def create_product(payload: CreateProductRequest, current_user: dict = Depends(get_current_user)):
    if current_user["role"] != "manager":
        raise HTTPException(status_code=403, detail="Manager access required.")

    conn = get_db_connection()
    cursor = conn.cursor()
    try:
        cursor.execute("BEGIN IMMEDIATE")
        cursor.execute("""
            INSERT INTO products (sku, name, cost_price, selling_price, current_stock, reorder_threshold, vat_percent)
            VALUES (?, ?, ?, ?, ?, ?, ?)
        """, (payload.sku.strip(), payload.name.strip(), payload.cost_price, 
              payload.selling_price, payload.initial_stock, payload.reorder_threshold, payload.vat_percent))
        new_id = cursor.lastrowid

        cursor.execute("""
            INSERT INTO inventory_logs 
            (product_id, change_type, quantity_changed, previous_stock, new_stock, details, performed_by)
            VALUES (?, 'PRODUCT_CREATED', ?, 0, ?, ?, ?)
        """, (new_id, payload.initial_stock, payload.initial_stock, 
              f"Added item '{payload.name}' at cost ${payload.cost_price}, sell ${payload.selling_price}, VAT {payload.vat_percent}%", 
              current_user["email"]))

        conn.commit()
        return {"status": "success", "id": new_id, "sku": payload.sku}
    except sqlite3.IntegrityError:
        conn.rollback()
        raise HTTPException(status_code=409, detail=f"SKU '{payload.sku}' already exists.")
    except Exception as e:
        conn.rollback()
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        conn.close()

@app.patch("/api/products/{sku}")
def update_product(sku: str, payload: UpdateProductRequest, current_user: dict = Depends(get_current_user)):
    if current_user["role"] != "manager":
        raise HTTPException(status_code=403, detail="Manager access required.")

    conn = get_db_connection()
    cursor = conn.cursor()

    cursor.execute("SELECT * FROM products WHERE sku = ?", (sku,))
    product = cursor.fetchone()
    if not product:
        conn.close()
        raise HTTPException(status_code=404, detail="Product not found.")

    updates, values, log_changes = [], [], []

    if payload.name is not None and payload.name != product["name"]:
        updates.append("name = ?")
        values.append(payload.name)
        log_changes.append(f"Name: {product['name']} -> {payload.name}")

    if payload.cost_price is not None and payload.cost_price != product["cost_price"]:
        updates.append("cost_price = ?")
        values.append(payload.cost_price)
        log_changes.append(f"Cost: ${product['cost_price']} -> ${payload.cost_price}")

    if payload.selling_price is not None and payload.selling_price != product["selling_price"]:
        updates.append("selling_price = ?")
        values.append(payload.selling_price)
        log_changes.append(f"Price: ${product['selling_price']} -> ${payload.selling_price}")

    if payload.vat_percent is not None and payload.vat_percent != product["vat_percent"]:
        updates.append("vat_percent = ?")
        values.append(payload.vat_percent)
        log_changes.append(f"VAT: {product['vat_percent']}% -> {payload.vat_percent}%")

    if not updates:
        conn.close()
        return {"status": "no_changes"}

    values.append(sku)
    try:
        cursor.execute("BEGIN IMMEDIATE")
        cursor.execute(f"UPDATE products SET {', '.join(updates)} WHERE sku = ?", values)

        cursor.execute("""
            INSERT INTO inventory_logs 
            (product_id, change_type, quantity_changed, previous_stock, new_stock, details, performed_by)
            VALUES (?, 'PRICE_UPDATE', 0, ?, ?, ?, ?)
        """, (product["id"], product["current_stock"], product["current_stock"], 
              "; ".join(log_changes), current_user["email"]))

        conn.commit()
        return {"status": "success", "sku": sku, "changes": log_changes}
    except Exception as e:
        conn.rollback()
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        conn.close()

@app.post("/api/products/restock")
def restock_product(payload: RestockRequest, current_user: dict = Depends(get_current_user)):
    if current_user["role"] != "manager":
        raise HTTPException(status_code=403, detail="Manager access required.")

    conn = get_db_connection()
    cursor = conn.cursor()

    try:
        cursor.execute("BEGIN IMMEDIATE")
        cursor.execute("SELECT id, current_stock, name FROM products WHERE sku = ?", (payload.sku,))
        product = cursor.fetchone()
        if not product:
            raise HTTPException(status_code=404, detail="Product not found")

        prev_stock = product["current_stock"]
        new_stock = prev_stock + payload.quantity_added

        cursor.execute("UPDATE products SET current_stock = ? WHERE id = ?", (new_stock, product["id"]))
        cursor.execute("""
            INSERT INTO inventory_logs 
            (product_id, change_type, quantity_changed, previous_stock, new_stock, details, performed_by)
            VALUES (?, 'RESTOCK', ?, ?, ?, ?, ?)
        """, (product["id"], payload.quantity_added, prev_stock, new_stock, 
              f"Restocked +{payload.quantity_added} units ({payload.reason})", current_user["email"]))

        conn.commit()
        return {"status": "success", "sku": payload.sku, "previous_stock": prev_stock, "new_stock": new_stock}
    except HTTPException:
        conn.rollback()
        raise
    except Exception as e:
        conn.rollback()
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        conn.close()

@app.post("/api/sales", status_code=status.HTTP_201_CREATED)
def record_sale(payload: SaleRequest, current_user: dict = Depends(get_current_user)):
    conn = get_db_connection()
    cursor = conn.cursor()

    try:
        cursor.execute("BEGIN IMMEDIATE")
        cursor.execute("SELECT id, cost_price, selling_price, current_stock FROM products WHERE sku = ?", (payload.sku,))
        product = cursor.fetchone()

        if not product:
            raise HTTPException(status_code=404, detail="Product not found")

        p_id = product["id"]
        cost_price = product["cost_price"]
        selling_price = product["selling_price"]
        current_stock = product["current_stock"]

        if current_stock < payload.quantity:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=f"Only {current_stock} units left in stock!"
            )

        new_stock = current_stock - payload.quantity
        rev = round(payload.quantity * selling_price, 2)
        profit = round((selling_price - cost_price) * payload.quantity, 2)

        cursor.execute("UPDATE products SET current_stock = ? WHERE id = ?", (new_stock, p_id))
        cursor.execute(
            """INSERT INTO sales (product_id, quantity, unit_selling_price, total_revenue, gross_profit)
               VALUES (?, ?, ?, ?, ?)""",
            (p_id, payload.quantity, selling_price, rev, profit)
        )

        cursor.execute("""
            INSERT INTO inventory_logs 
            (product_id, change_type, quantity_changed, previous_stock, new_stock, details, performed_by)
            VALUES (?, 'SALE', ?, ?, ?, ?, ?)
        """, (p_id, -payload.quantity, current_stock, new_stock, 
              f"Sold {payload.quantity} units @ ${selling_price}", current_user["email"]))

        conn.commit()
        return {"status": "success", "sku": payload.sku, "quantity_sold": payload.quantity, "remaining_stock": new_stock}
    except HTTPException:
        conn.rollback()
        raise
    except Exception as e:
        conn.rollback()
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        conn.close()

@app.get("/api/analytics")
def get_analytics(current_user: dict = Depends(get_current_user)):
    if current_user["role"] != "manager":
        raise HTTPException(status_code=403, detail="Manager access required.")

    conn = get_db_connection()
    cursor = conn.cursor()

    cursor.execute("""
        SELECT 
            COALESCE(SUM(total_revenue), 0.0) AS total_revenue,
            COALESCE(SUM(gross_profit), 0.0) AS total_gross_profit,
            COALESCE(SUM(quantity), 0) AS total_units_sold
        FROM sales
    """)
    summary = cursor.fetchone()

    cursor.execute("""
        SELECT p.name, SUM(s.quantity) AS units_sold, ROUND(SUM(s.total_revenue), 2) AS revenue
        FROM sales s JOIN products p ON s.product_id = p.id
        GROUP BY p.id ORDER BY units_sold DESC LIMIT 3
    """)
    top_volume = [dict(row) for row in cursor.fetchall()]

    cursor.execute("""
        SELECT p.name, ROUND(SUM(s.gross_profit), 2) AS profit
        FROM sales s JOIN products p ON s.product_id = p.id
        GROUP BY p.id ORDER BY profit DESC LIMIT 3
    """)
    top_profit = [dict(row) for row in cursor.fetchall()]

    cursor.execute("SELECT COALESCE(SUM(amount), 0.0) AS total_expenses FROM expenses")
    total_expenses = cursor.fetchone()["total_expenses"]

    conn.close()

    total_rev = round(summary["total_revenue"], 2)
    total_prof = round(summary["total_gross_profit"], 2)
    margin_pct = round((total_prof / total_rev * 100), 1) if total_rev > 0 else 0.0

    return {
        "total_revenue": total_rev,
        "total_gross_profit": total_prof,
        "total_expenses": round(total_expenses, 2),
        "net_profit": round(total_prof - total_expenses, 2),
        "total_units_sold": summary["total_units_sold"],
        "margin_percentage": margin_pct,
        "top_by_volume": top_volume,
        "top_by_profit": top_profit,
    }

@app.post("/api/expenses", status_code=status.HTTP_201_CREATED)
def log_expense(payload: ExpenseRequest, current_user: dict = Depends(get_current_user)):
    if current_user["role"] != "manager":
        raise HTTPException(status_code=403, detail="Manager access required.")

    conn = get_db_connection()
    cursor = conn.cursor()
    try:
        cursor.execute("BEGIN IMMEDIATE")
        cursor.execute("""
            INSERT INTO expenses (category, description, amount, logged_by)
            VALUES (?, ?, ?, ?)
        """, (payload.category, payload.description, payload.amount, current_user["email"]))
        exp_id = cursor.lastrowid

        cursor.execute("""
            INSERT INTO inventory_logs 
            (change_type, details, performed_by)
            VALUES ('EXPENSE_LOGGED', ?, ?)
        """, (f"Logged ${payload.amount} ({payload.category}): {payload.description}", current_user["email"]))

        conn.commit()
        return {"status": "success", "id": exp_id}
    except Exception as e:
        conn.rollback()
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        conn.close()

@app.get("/api/logs")
def get_audit_logs(current_user: dict = Depends(get_current_user)):
    if current_user["role"] != "manager":
        raise HTTPException(status_code=403, detail="Manager access required.")

    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("""
        SELECT l.*, p.name as product_name, p.sku
        FROM inventory_logs l
        LEFT JOIN products p ON l.product_id = p.id
        ORDER BY l.created_at DESC
        LIMIT 100
    """)
    logs = [dict(row) for row in cursor.fetchall()]
    conn.close()
    return logs

@app.post("/api/sales/upload-csv")
async def upload_sales_csv(
    file: UploadFile = File(...),
    current_user: dict = Depends(get_current_user)
):
    if current_user["role"] != "manager":
        raise HTTPException(status_code=403, detail="Manager access required.")

    contents = await file.read()
    try:
        df = pd.read_csv(io.BytesIO(contents))
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Failed to parse CSV: {str(e)}")

    required_cols = {"sku", "quantity", "sold_price"}
    if not required_cols.issubset(set(df.columns)):
        missing = required_cols - set(df.columns)
        raise HTTPException(status_code=422, detail=f"Missing required columns: {list(missing)}")

    conn = get_db_connection()
    cursor = conn.cursor()
    processed_count = 0
    errors = []

    for idx, row in df.iterrows():
        row_num = idx + 2
        raw_sku = row.get("sku")
        raw_qty = row.get("quantity")
        raw_price = row.get("sold_price")

        if pd.isna(raw_sku) or str(raw_sku).strip() == "":
            errors.append({"row": row_num, "sku": "N/A", "reason": "SKU is empty."})
            continue

        sku = str(raw_sku).strip()

        try:
            qty = int(raw_qty)
            price = float(raw_price)
            if qty <= 0 or price <= 0:
                errors.append({"row": row_num, "sku": sku, "reason": "Quantity and price must be > 0."})
                continue
        except (ValueError, TypeError):
            errors.append({"row": row_num, "sku": sku, "reason": "Non-numeric values in numeric fields."})
            continue

        cursor.execute("SELECT id, cost_price, current_stock FROM products WHERE sku = ?", (sku,))
        product = cursor.fetchone()

        if not product:
            errors.append({"row": row_num, "sku": sku, "reason": "SKU not found in catalog."})
            continue

        p_id = product["id"]
        cost_price = product["cost_price"]
        current_stock = product["current_stock"]

        if current_stock < qty:
            errors.append({"row": row_num, "sku": sku, "reason": f"Insufficient stock: requested {qty}, available {current_stock}."})
            continue

        try:
            cursor.execute("BEGIN IMMEDIATE")
            new_stock = current_stock - qty
            rev = round(qty * price, 2)
            profit = round((price - cost_price) * qty, 2)

            cursor.execute("UPDATE products SET current_stock = ? WHERE id = ?", (new_stock, p_id))
            cursor.execute(
                "INSERT INTO sales (product_id, quantity, unit_selling_price, total_revenue, gross_profit) VALUES (?, ?, ?, ?, ?)",
                (p_id, qty, price, rev, profit)
            )
            cursor.execute("""
                INSERT INTO inventory_logs 
                (product_id, change_type, quantity_changed, previous_stock, new_stock, details, performed_by)
                VALUES (?, 'CSV_SALE', ?, ?, ?, ?, ?)
            """, (p_id, -qty, current_stock, new_stock, f"Batch imported sale of {qty} units @ ${price}", current_user["email"]))

            conn.commit()
            processed_count += 1
        except Exception as tx_err:
            conn.rollback()
            errors.append({"row": row_num, "sku": sku, "reason": f"Transaction error: {str(tx_err)}"})

    conn.close()
    return {
        "status": "completed",
        "total_records": len(df),
        "successful_records": processed_count,
        "failed_records": len(errors),
        "errors": errors
    }

if __name__ == "__main__":
    import uvicorn
    uvicorn.run("main:app", host="127.0.0.1", port=8000, reload=True)