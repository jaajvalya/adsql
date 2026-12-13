#!/usr/bin/env python3
"""Generate synthetic ecommerce rows and optionally load them into PostgreSQL.

Defaults to 100_000 rows per table with unique integer PKs and FK-safe refs.
Uses the stdlib + local ``psql`` (COPY FROM STDIN). Credentials come from a
``.env`` file (``PGUSER``, ``PGPASSWORD``, and optionally ``PGHOST`` /
``PGPORT`` / ``PGDATABASE``). Existing process env vars win over ``.env``.
Never commit real secrets — use ``.env.example`` as a template.

Examples
--------
# Write CSVs only
python3 generate_ecommerce_data.py --out-dir /tmp/ecom_csv --rows 100000

# Apply DDL + load into datahive (destructive: drops ecom_* tables first)
# Put PGUSER / PGPASSWORD in .env (repo root or scripts/), then:
python3 generate_ecommerce_data.py \\
  --host localhost --port 5432 --dbname datahive \\
  --rows 100000 --apply-ddl --load --yes

Load order: customers → products → buys → returns → warranty →
product_complaints → service_complaints → offers.
"""

from __future__ import annotations

import argparse
import csv
import io
import os
import subprocess
import sys
from datetime import date, timedelta
from pathlib import Path
from typing import Iterable, Iterator, Sequence

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parents[2]  # …/adsql


def load_dotenv(path: Path, *, override: bool = False) -> bool:
    """Load KEY=VALUE pairs from a .env file into os.environ (stdlib only).

    Skips blank lines and comments. Does not override existing env vars unless
    ``override`` is True. Returns True if the file was found and read.
    """
    if not path.is_file():
        return False
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("export "):
            line = line[7:].strip()
        if "=" not in line:
            continue
        key, _, value = line.partition("=")
        key = key.strip()
        value = value.strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in "'\"":
            value = value[1:-1]
        if not key:
            continue
        if override or key not in os.environ:
            os.environ[key] = value
    return True


def resolve_dotenv(explicit: Path | None) -> Path | None:
    """Pick .env path: --env-file, else first hit among common locations."""
    if explicit is not None:
        return explicit
    candidates = (
        Path.cwd() / ".env",
        SCRIPT_DIR / ".env",
        REPO_ROOT / ".env",
        SCRIPT_DIR.parent / ".env",  # docs/ecommerce-data/.env
    )
    for path in candidates:
        if path.is_file():
            return path
    return None


def bootstrap_env(env_file: Path | None = None) -> Path | None:
    """Load .env before argparse defaults are read. Returns path used, if any."""
    path = resolve_dotenv(env_file)
    if path is None:
        return None
    load_dotenv(path, override=False)
    return path

DATE_START = date(2000, 1, 1)
DATE_END = date(2026, 12, 13)
DATE_SPAN_DAYS = (DATE_END - DATE_START).days  # inclusive span via % (days+1)

CATEGORIES = (
    "mobile",
    "laptop",
    "electronics",
    "clothing",
    "accessories",
    "home decor",
    "stationaries",
    "furniture",
    "TV",
    "washing machine",
    "cosmetics",
    "perfumes",
)
BRANDS = ("BrandA", "BrandB", "BrandC", "BrandD", "BrandE", "BrandF", "BrandG", "BrandH")
CITIES = (
    ("Mumbai", "MH"),
    ("Delhi", "DL"),
    ("Bengaluru", "KA"),
    ("Chennai", "TN"),
    ("Hyderabad", "TS"),
    ("Pune", "MH"),
    ("Kolkata", "WB"),
    ("Ahmedabad", "GJ"),
)
CUSTOMER_STATUSES = ("active", "inactive", "churned", "suspended")
PRODUCT_STATUSES = ("active", "out_of_stock", "discontinued")
PAYMENT_METHODS = ("upi", "card", "cod", "netbanking", "wallet")
ORDER_STATUSES = ("processing", "shipped", "completed", "cancelled", "refunded")
RETURN_REASONS = (
    "defective",
    "wrong_item",
    "size_mismatch",
    "damaged_in_transit",
    "not_as_described",
    "changed_mind",
    "late_delivery",
    "quality_issue",
    "missing_parts",
    "expired_product",
)
RETURN_STATUSES = ("requested", "approved", "picked_up", "completed", "rejected", "refunded")
WARRANTY_MONTHS = (6, 12, 24, 36)
WARRANTY_STATUSES = ("active", "expired", "void", "claimed")
PROD_COMPLAINT_TYPES = (
    "defect",
    "quality",
    "performance",
    "missing_accessory",
    "safety",
    "counterfeit",
    "packaging",
)
SVC_COMPLAINT_TYPES = (
    "delivery",
    "installation",
    "customer_support",
    "payment",
    "refund_delay",
    "packaging",
    "app_experience",
    "pickup",
)
COMPLAINT_STATUSES = ("open", "in_progress", "resolved", "closed", "escalated", "rejected")
OFFER_STATUSES = ("active", "scheduled", "expired", "paused")

TABLE_ORDER = (
    "ecom_customer_tbl",
    "ecom_products_tbl",
    "ecom_buy_products_tbl",
    "ecom_return_products_tbl",
    "ecom_product_warranty_tbl",
    "ecom_product_complaints_tbl",
    "ecom_service_complaints_tbl",
    "ecom_products_offers_tbl",
)

HEADERS = {
    "ecom_customer_tbl": [
        "customer_id",
        "full_name",
        "email",
        "phone",
        "address_line1",
        "address_line2",
        "city",
        "state",
        "postal_code",
        "country",
        "signup_date",
        "status",
    ],
    "ecom_products_tbl": [
        "product_id",
        "product_name",
        "category",
        "brand",
        "price",
        "cost",
        "stock_qty",
        "created_at",
        "status",
    ],
    "ecom_buy_products_tbl": [
        "buy_id",
        "order_id",
        "customer_id",
        "product_id",
        "quantity",
        "unit_price",
        "line_total",
        "order_date",
        "payment_method",
        "order_status",
    ],
    "ecom_return_products_tbl": [
        "return_id",
        "buy_id",
        "order_id",
        "customer_id",
        "product_id",
        "return_date",
        "quantity",
        "reason",
        "status",
    ],
    "ecom_product_warranty_tbl": [
        "warranty_id",
        "product_id",
        "customer_id",
        "buy_id",
        "start_date",
        "end_date",
        "warranty_months",
        "status",
    ],
    "ecom_product_complaints_tbl": [
        "complaint_id",
        "customer_id",
        "product_id",
        "buy_id",
        "complaint_date",
        "complaint_type",
        "description",
        "status",
    ],
    "ecom_service_complaints_tbl": [
        "complaint_id",
        "customer_id",
        "buy_id",
        "order_id",
        "complaint_date",
        "service_type",
        "description",
        "status",
    ],
    "ecom_products_offers_tbl": [
        "offer_id",
        "product_id",
        "offer_name",
        "discount_type",
        "discount_pct",
        "discount_amount",
        "start_date",
        "end_date",
        "status",
    ],
}


def day_offset(i: int) -> date:
    """Deterministic date in [DATE_START, DATE_END]."""
    return DATE_START + timedelta(days=i % (DATE_SPAN_DAYS + 1))


def money(cents: int) -> str:
    return f"{cents / 100:.2f}"


def pick(seq: Sequence[str], i: int) -> str:
    return seq[i % len(seq)]


def gen_customers(n: int) -> Iterator[list[str]]:
    """PK customer_id = 1..n (unique). email unique via customer_id."""
    for i in range(1, n + 1):
        city, state = CITIES[(i - 1) % len(CITIES)]
        addr2 = "" if i % 4 == 0 else f"Apt {i % 500}"
        yield [
            str(i),
            f"Customer {i}",
            f"user{i}@example.com",
            f"+91{9000000000 + (i % 1000000000)}",
            f"{i} Main Street",
            addr2,
            city,
            state,
            f"{100000 + (i % 900000):06d}",
            "India",
            day_offset(i).isoformat(),
            pick(CUSTOMER_STATUSES, i),
        ]


def gen_products(n: int) -> Iterator[list[str]]:
    """PK product_id = 1..n (unique). All required categories present."""
    for i in range(1, n + 1):
        price_cents = 1000 + (i % 999000)
        cost_cents = max(100, price_cents // 2)
        yield [
            str(i),
            f"Product SKU {i}",
            pick(CATEGORIES, i - 1),
            pick(BRANDS, i),
            money(price_cents),
            money(cost_cents),
            str(i % 5000),
            day_offset(i).isoformat(),
            pick(PRODUCT_STATUSES, i),
        ]


def gen_buys(n: int, n_customers: int, n_products: int) -> Iterator[list[str]]:
    """PK buy_id = 1..n (unique). FKs wrap within parent ranges."""
    if n_customers < 1 or n_products < 1:
        raise ValueError("customers and products must be >= 1 before buys")
    for i in range(1, n + 1):
        qty = 1 + (i % 5)
        unit_cents = 1000 + (i % 999000)
        customer_id = ((i - 1) % n_customers) + 1
        product_id = ((i - 1) % n_products) + 1
        order_id = (i + 2) // 3  # shared across ~3 line items; not a PK
        yield [
            str(i),
            str(order_id),
            str(customer_id),
            str(product_id),
            str(qty),
            money(unit_cents),
            money(unit_cents * qty),
            day_offset(i).isoformat(),
            pick(PAYMENT_METHODS, i),
            pick(ORDER_STATUSES, i),
        ]


def gen_returns(
    n: int, n_buys: int, n_customers: int, n_products: int
) -> Iterator[list[str]]:
    """PK return_id = 1..n (unique). buy_id always references an existing buy."""
    for i in range(1, n + 1):
        buy_id = ((i - 1) % n_buys) + 1
        order_id = (buy_id + 2) // 3
        customer_id = ((buy_id - 1) % n_customers) + 1
        product_id = ((buy_id - 1) % n_products) + 1
        yield [
            str(i),
            str(buy_id),
            str(order_id),
            str(customer_id),
            str(product_id),
            day_offset(i + 7).isoformat(),
            str(1 + (i % 3)),
            pick(RETURN_REASONS, i),
            pick(RETURN_STATUSES, i),
        ]


def gen_warranty(
    n: int, n_buys: int, n_customers: int, n_products: int
) -> Iterator[list[str]]:
    """PK warranty_id = 1..n (unique)."""
    for i in range(1, n + 1):
        buy_id = ((i - 1) % n_buys) + 1
        customer_id = ((buy_id - 1) % n_customers) + 1
        product_id = ((buy_id - 1) % n_products) + 1
        months = WARRANTY_MONTHS[(i - 1) % len(WARRANTY_MONTHS)]
        start = day_offset(i)
        end = start + timedelta(days=months * 30)
        yield [
            str(i),
            str(product_id),
            str(customer_id),
            str(buy_id),
            start.isoformat(),
            end.isoformat(),
            str(months),
            pick(WARRANTY_STATUSES, i),
        ]


def gen_product_complaints(
    n: int, n_buys: int, n_customers: int, n_products: int
) -> Iterator[list[str]]:
    """PK complaint_id = 1..n (unique)."""
    for i in range(1, n + 1):
        buy_id = ((i - 1) % n_buys) + 1
        customer_id = ((buy_id - 1) % n_customers) + 1
        product_id = ((buy_id - 1) % n_products) + 1
        yield [
            str(i),
            str(customer_id),
            str(product_id),
            str(buy_id),
            day_offset(i + 3).isoformat(),
            pick(PROD_COMPLAINT_TYPES, i),
            f"Product complaint detail {i}",
            pick(COMPLAINT_STATUSES, i),
        ]


def gen_service_complaints(n: int, n_buys: int, n_customers: int) -> Iterator[list[str]]:
    """PK complaint_id = 1..n (unique). ~1/7 rows have NULL buy_id+order_id."""
    for i in range(1, n + 1):
        customer_id = ((i - 1) % n_customers) + 1
        if i % 7 == 0:
            buy_id, order_id = "", ""
        else:
            buy_id_i = ((i - 1) % n_buys) + 1
            buy_id = str(buy_id_i)
            order_id = str((buy_id_i + 2) // 3)
        yield [
            str(i),
            str(customer_id),
            buy_id,
            order_id,
            day_offset(i + 5).isoformat(),
            pick(SVC_COMPLAINT_TYPES, i),
            f"Service complaint detail {i}",
            pick(COMPLAINT_STATUSES, i),
        ]


def gen_offers(n: int, n_products: int) -> Iterator[list[str]]:
    """PK offer_id = 1..n (unique)."""
    for i in range(1, n + 1):
        product_id = ((i - 1) % n_products) + 1
        start = day_offset(i)
        end = start + timedelta(days=30 + (i % 60))
        if end > DATE_END:
            end = DATE_END
        if end < start:
            end = start
        if i % 2 == 0:
            dtype, pct, amt = "percent", f"{5 + (i % 50):.2f}", ""
        else:
            dtype, pct, amt = "amount", "", money(10 + (i % 500))
        yield [
            str(i),
            str(product_id),
            f"Offer {i}",
            dtype,
            pct,
            amt,
            start.isoformat(),
            end.isoformat(),
            pick(OFFER_STATUSES, i),
        ]


GENERATORS = {
    "ecom_customer_tbl": lambda n, caps: gen_customers(n),
    "ecom_products_tbl": lambda n, caps: gen_products(n),
    "ecom_buy_products_tbl": lambda n, caps: gen_buys(
        n, caps["customers"], caps["products"]
    ),
    "ecom_return_products_tbl": lambda n, caps: gen_returns(
        n, caps["buys"], caps["customers"], caps["products"]
    ),
    "ecom_product_warranty_tbl": lambda n, caps: gen_warranty(
        n, caps["buys"], caps["customers"], caps["products"]
    ),
    "ecom_product_complaints_tbl": lambda n, caps: gen_product_complaints(
        n, caps["buys"], caps["customers"], caps["products"]
    ),
    "ecom_service_complaints_tbl": lambda n, caps: gen_service_complaints(
        n, caps["buys"], caps["customers"]
    ),
    "ecom_products_offers_tbl": lambda n, caps: gen_offers(n, caps["products"]),
}


def assert_unique_pks(table: str, rows: Iterable[list[str]], pk_index: int = 0) -> int:
    seen: set[str] = set()
    count = 0
    for row in rows:
        pk = row[pk_index]
        if pk in seen:
            raise AssertionError(f"Duplicate PK in {table}: {pk}")
        seen.add(pk)
        count += 1
    return count


def write_csv(path: Path, header: list[str], rows: Iterator[list[str]]) -> int:
    path.parent.mkdir(parents=True, exist_ok=True)
    count = 0
    with path.open("w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh, lineterminator="\n")
        w.writerow(header)
        for row in rows:
            w.writerow(row)
            count += 1
    return count


def rows_to_csv_bytes(header: list[str], rows: Iterator[list[str]]) -> tuple[bytes, int]:
    buf = io.StringIO()
    w = csv.writer(buf, lineterminator="\n")
    w.writerow(header)
    count = 0
    for row in rows:
        w.writerow(row)
        count += 1
    return buf.getvalue().encode("utf-8"), count


def psql_env(args: argparse.Namespace) -> dict[str, str]:
    env = os.environ.copy()
    # CLI --password overrides .env / process env for the child psql only.
    if args.password:
        env["PGPASSWORD"] = args.password
    elif not env.get("PGPASSWORD"):
        # Keep key absent rather than empty — psql will then try peer/.pgpass.
        env.pop("PGPASSWORD", None)
    return env


def run_psql(args: argparse.Namespace, sql: str, *, stdin: bytes | None = None) -> None:
    cmd = [
        "psql",
        "-h",
        args.host,
        "-p",
        str(args.port),
        "-U",
        args.user,
        "-d",
        args.dbname,
        "-v",
        "ON_ERROR_STOP=1",
        "-c",
        sql,
    ]
    proc = subprocess.run(
        cmd,
        input=stdin,
        env=psql_env(args),
        capture_output=True,
    )
    if proc.returncode != 0:
        sys.stderr.write(proc.stderr.decode("utf-8", errors="replace"))
        raise SystemExit(f"psql failed ({proc.returncode}): {sql[:120]}…")


def apply_ddl(args: argparse.Namespace, ddl_path: Path) -> None:
    cmd = [
        "psql",
        "-h",
        args.host,
        "-p",
        str(args.port),
        "-U",
        args.user,
        "-d",
        args.dbname,
        "-v",
        "ON_ERROR_STOP=1",
        "-c",
        "SET search_path TO public;",
        "-f",
        str(ddl_path),
    ]
    proc = subprocess.run(cmd, env=psql_env(args), capture_output=True)
    if proc.returncode != 0:
        sys.stderr.write(proc.stderr.decode("utf-8", errors="replace"))
        raise SystemExit(f"DDL apply failed ({proc.returncode})")
    print(f"Applied DDL: {ddl_path}", flush=True)


def copy_table(args: argparse.Namespace, table: str, header: list[str], rows: Iterator[list[str]]) -> int:
    data, count = rows_to_csv_bytes(header, rows)
    cols = ", ".join(header)
    sql = (
        f"SET search_path TO public; "
        f"COPY {table} ({cols}) FROM STDIN WITH (FORMAT csv, HEADER true, NULL '');"
    )
    cmd = [
        "psql",
        "-h",
        args.host,
        "-p",
        str(args.port),
        "-U",
        args.user,
        "-d",
        args.dbname,
        "-v",
        "ON_ERROR_STOP=1",
        "-c",
        sql,
    ]
    proc = subprocess.run(cmd, input=data, env=psql_env(args), capture_output=True)
    if proc.returncode != 0:
        sys.stderr.write(proc.stderr.decode("utf-8", errors="replace"))
        raise SystemExit(f"COPY failed for {table} ({proc.returncode})")
    return count


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    # Pre-parse --env-file so .env is loaded before defaults are bound.
    pre = argparse.ArgumentParser(add_help=False)
    pre.add_argument("--env-file", type=Path, default=None)
    pre_args, _ = pre.parse_known_args(argv)
    loaded = bootstrap_env(pre_args.env_file)

    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument(
        "--env-file",
        type=Path,
        default=None,
        help="Path to .env with PGUSER/PGPASSWORD (default: search cwd, scripts/, repo root)",
    )
    p.add_argument("--rows", type=int, default=100_000, help="Rows per table (default: 100000)")
    p.add_argument(
        "--out-dir",
        type=Path,
        default=None,
        help="If set, write one CSV per table here (header row included)",
    )
    p.add_argument("--host", default=os.environ.get("PGHOST", "localhost"))
    p.add_argument("--port", type=int, default=int(os.environ.get("PGPORT", "5432")))
    p.add_argument(
        "--user",
        default=os.environ.get("PGUSER", "postgres"),
        help="Postgres user (default: PGUSER from .env/env, else postgres)",
    )
    p.add_argument("--dbname", default=os.environ.get("PGDATABASE", "datahive"))
    p.add_argument(
        "--password",
        default=None,
        help="Optional override; default is PGPASSWORD from .env or the environment",
    )
    p.add_argument(
        "--ddl",
        type=Path,
        default=SCRIPT_DIR.parent / "ddl" / "01_create_ecommerce_tables.sql",
    )
    p.add_argument("--apply-ddl", action="store_true", help="Run DDL (drops/recreates ecom_* tables)")
    p.add_argument("--load", action="store_true", help="COPY generated rows into PostgreSQL")
    p.add_argument(
        "--validate-pks",
        action="store_true",
        default=True,
        help="Assert unique PKs while generating (default: on)",
    )
    p.add_argument("--no-validate-pks", action="store_false", dest="validate_pks")
    p.add_argument(
        "--yes",
        action="store_true",
        help="Required together with --apply-ddl to confirm destructive reset",
    )
    args = p.parse_args(argv)
    args.env_file_loaded = loaded
    # Normalize password: CLI wins, else PGPASSWORD from .env/env.
    if args.password is None:
        args.password = os.environ.get("PGPASSWORD") or None
    return args


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    n = args.rows
    if n < 1:
        raise SystemExit("--rows must be >= 1")

    if args.env_file_loaded:
        print(f"Loaded credentials from {args.env_file_loaded}", flush=True)
    elif args.load or args.apply_ddl:
        print(
            "No .env found (searched cwd, scripts/, repo root). "
            "Relying on process env / defaults. Copy .env.example → .env.",
            flush=True,
        )

    if (args.load or args.apply_ddl) and not (args.password or os.environ.get("PGPASSWORD")):
        raise SystemExit(
            "PGPASSWORD is required for --load/--apply-ddl. "
            "Set it in .env (see .env.example) or pass --password."
        )

    # Parent/child caps: each table gets exactly n rows; FKs wrap within n.
    caps = {"customers": n, "products": n, "buys": n}

    if args.apply_ddl and not args.yes:
        raise SystemExit("Refusing --apply-ddl without --yes (drops existing ecom_* tables)")

    if args.apply_ddl:
        if not args.ddl.is_file():
            raise SystemExit(f"DDL not found: {args.ddl}")
        apply_ddl(args, args.ddl)

    if not args.out_dir and not args.load:
        # Default: write CSVs next to script under ./out_csv
        args.out_dir = Path.cwd() / "ecom_synthetic_csv"

    counts: dict[str, int] = {}

    for table in TABLE_ORDER:
        header = HEADERS[table]
        raw_rows = GENERATORS[table](n, caps)

        if args.validate_pks:
            # Materialize once for PK check + reuse
            materialized = list(raw_rows)
            assert_unique_pks(table, materialized, pk_index=0)
            rows_iter: Iterator[list[str]] = iter(materialized)
        else:
            rows_iter = raw_rows

        if args.out_dir:
            path = args.out_dir / f"{table}.csv"
            # Re-build iterator if we already consumed for load below
            if args.validate_pks:
                rows_for_csv: Iterator[list[str]] = iter(materialized)
            else:
                rows_for_csv = GENERATORS[table](n, caps)
            count = write_csv(path, header, rows_for_csv)
            counts[table] = count
            print(f"Wrote {count:>8} rows → {path}", flush=True)

        if args.load:
            if args.validate_pks:
                load_rows: Iterator[list[str]] = iter(materialized)
            elif args.out_dir:
                load_rows = GENERATORS[table](n, caps)
            else:
                load_rows = rows_iter
            count = copy_table(args, table, header, load_rows)
            counts[table] = count
            print(f"Loaded {count:>8} rows → {args.dbname}.public.{table}", flush=True)

    # Summary
    print("\nSummary (rows / unique PK = row count):", flush=True)
    for table in TABLE_ORDER:
        print(f"  {table}: {counts.get(table, n)}", flush=True)

    if args.load:
        run_psql(
            args,
            """
            SET search_path TO public;
            SELECT relname AS table_name, n_live_tup AS est_rows
            FROM pg_stat_user_tables
            WHERE schemaname = 'public' AND relname LIKE 'ecom_%'
            ORDER BY 1;
            """,
        )

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
