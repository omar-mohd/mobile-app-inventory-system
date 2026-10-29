import sqlite3

DB_NAME = "inventory.db"

def init_db():
    conn = sqlite3.connect(DB_NAME)
    cursor = conn.cursor()

    # Products Table
    cursor.execute("""
    CREATE TABLE IF NOT EXISTS products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sku TEXT UNIQUE NOT NULL,
        name TEXT NOT NULL,
        cost_price REAL NOT NULL,
        selling_price REAL NOT NULL,
        current_stock INTEGER NOT NULL CHECK (current_stock >= 0),
        reorder_threshold INTEGER NOT NULL DEFAULT 5
    )
    """)

    # Sales Table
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

    # Seed Sample Products
    sample_products = [
        ("COF-COL-250", "Colombian Supremo 250g", 12.00, 24.00, 35, 10),
        ("COF-ETH-250", "Ethiopian Yirgacheffe 250g", 14.50, 28.00, 6, 10),
        ("TEA-MAT-100", "Ceremonial Uji Matcha 100g", 18.00, 32.00, 3, 5),
        ("SYR-VAN-750", "Vanilla Bean Syrup 750ml", 6.00, 15.00, 18, 5),
        ("FLT-V60-100", "V60 Paper Filters 100pk", 3.20, 7.50, 2, 8),
    ]

    cursor.executemany("""
    INSERT OR IGNORE INTO products (sku, name, cost_price, selling_price, current_stock, reorder_threshold)
    VALUES (?, ?, ?, ?, ?, ?)
    """, sample_products)

    conn.commit()
    conn.close()
    print("Database initialized and sample data seeded successfully.")

if __name__ == "__main__":
    init_db()