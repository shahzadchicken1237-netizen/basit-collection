"""Chhoti si auto-migration: purani database tables mein naye columns add karta hai.

`Base.metadata.create_all` sirf nayi tables banata hai, maujooda table mein naya
column nahi jodta. Is liye naye (nullable) columns yahan likhein.
"""

from sqlalchemy import inspect, text
from sqlalchemy.engine import Engine

NEW_COLUMNS: dict[str, list[tuple[str, str]]] = {
    "store_settings": [
        ("payfast_merchant_id", "VARCHAR(40)"),
        ("payfast_secured_key", "VARCHAR(160)"),
        ("payfast_merchant_name", "VARCHAR(120)"),
        ("payfast_mode", "VARCHAR(10)"),
        ("payment_demo_mode", "BOOLEAN"),
        ("public_base_url", "VARCHAR(200)"),
    ],
}


def ensure_columns(engine: Engine) -> list[str]:
    added: list[str] = []
    insp = inspect(engine)
    with engine.begin() as conn:
        for table, cols in NEW_COLUMNS.items():
            if not insp.has_table(table):
                continue
            existing = {c["name"] for c in insp.get_columns(table)}
            for name, ddl in cols:
                if name not in existing:
                    conn.execute(text(f"ALTER TABLE {table} ADD COLUMN {name} {ddl}"))
                    added.append(f"{table}.{name}")
    return added
