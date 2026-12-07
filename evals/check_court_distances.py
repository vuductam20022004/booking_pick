"""Run the catalog's native SQL against controlled points and audit local seed data."""

import math
import re
from pathlib import Path

import pyodbc

ROOT = Path(__file__).resolve().parents[1]
JAVA = ROOT / "demo/src/main/java/com/example/demo/repository/SanRepository.java"
SEED = ROOT / "demo/src/main/resources/db/migration/008_seed_toa_do_san.sql"
ORIGIN = (21.03, 105.79)
EARTH_RADIUS_M = 6_371_000
SAMPLES = (
    (1, "same point", 0),
    (2, "under five meters", 4),
    (3, "farther of two close points", 44),
    (4, "nearer of two close points", 42),
    (5, "inside 1 km", 998),
    (6, "outside 1 km", 1004),
    (7, "kilometers", 2460),
)


def distance_query():
    source = JAVA.read_text(encoding="utf-8")
    before_method = source.split("List<Object[]> findSanGanToaDo(", 1)[0]
    annotation = before_method.rsplit("@Query(value = ", 1)[1].split("nativeQuery", 1)[0]
    sql = "".join(re.findall(r'"([^"]+)"', annotation))
    names = re.findall(r":(\w+)", sql)
    return re.sub(r":\w+", "CONVERT(FLOAT, ?)", sql), names


def haversine_m(lat, lng):
    from_lat, from_lng = map(math.radians, ORIGIN)
    to_lat, to_lng = map(math.radians, (lat, lng))
    hav = math.sin((to_lat - from_lat) / 2) ** 2
    hav += math.cos(from_lat) * math.cos(to_lat) * math.sin((to_lng - from_lng) / 2) ** 2
    return 2 * EARTH_RADIUS_M * math.atan2(math.sqrt(hav), math.sqrt(max(0, 1 - hav)))


def fixtures():
    points = []
    for sample_id, _, meters in SAMPLES:
        lat = ORIGIN[0] + math.degrees(meters / EARTH_RADIUS_M)
        points.append(f"({sample_id}, {lat:.6f}, {ORIGIN[1]:.6f})")
    points.append("(8, NULL, NULL)")
    values = ", ".join(points)
    return f"""
        WITH san AS (
            SELECT id, 'Check point' AS nameSan, NULL AS diaChi, NULL AS gioMoCua,
                   NULL AS chuThich, NULL AS tienIch, NULL AS rating, NULL AS images,
                   CAST(latitude AS DECIMAL(9,6)) AS latitude,
                   CAST(longitude AS DECIMAL(9,6)) AS longitude
            FROM (VALUES {values}) AS points(id, latitude, longitude)
        )
    """


def query_rows(cursor, radius, source=""):
    sql, names = distance_query()
    values = {"lat": ORIGIN[0], "lng": ORIGIN[1], "banKinhKm": radius}
    return cursor.execute(source + sql, [values[name] for name in names]).fetchall()


def stored_coordinates(cursor):
    seed_keys = set(
        (name.casefold(), float(lat), float(lng))
        for name, lat, lng in re.findall(
            r"\(N'([^']+)',\s*(-?[\d.]+),\s*(-?[\d.]+)\)",
            SEED.read_text(encoding="utf-8"),
        )
    )
    rows = cursor.execute(
        "SELECT nameSan, latitude, longitude FROM dbo.san WHERE nameSan IS NOT NULL"
    ).fetchall()
    missing = sum(lat is None or lng is None for _, lat, lng in rows)
    matching = sum(
        (name.strip().casefold(), float(lat), float(lng)) in seed_keys
        for name, lat, lng in rows if lat is not None and lng is not None
    )
    print(f"DB: {len(rows)} named courts, {missing} missing coordinates, {matching} matching seed 008")
    return len(rows), missing, matching


def main():
    conn = pyodbc.connect(
        "DRIVER={ODBC Driver 17 for SQL Server};SERVER=localhost,1433;"
        "DATABASE=appDatSan;Trusted_Connection=yes;TrustServerCertificate=yes;"
        "ApplicationIntent=ReadOnly;",
        timeout=5,
    )
    try:
        cursor = conn.cursor()
        source = fixtures()
        rows = query_rows(cursor, 100_000, source)
        by_id = {row[0]: row for row in rows}
        errors = []
        for sample_id, label, _ in SAMPLES:
            lat, lng, km = by_id[sample_id][8:11]
            expected_m = haversine_m(float(lat), float(lng))
            returned_m = float(km) * 1000
            errors.append(abs(expected_m - returned_m))
            print(f"{label}: reference {expected_m:.2f} m, SQL {returned_m:g} m")

        within_radius = {row[0] for row in query_rows(cursor, 1, source)}
        near_order = [row[0] for row in rows if row[0] in (3, 4)]
        print(f"Close point order: {near_order}, expected [4, 3]")
        print(f"Point outside 1 km returned for 1 km radius: {6 in within_radius}")
        total, missing, matching = stored_coordinates(cursor)
        live_rows = query_rows(cursor, 100_000)
        live_errors = [
            abs(haversine_m(float(lat), float(lng)) - float(km) * 1000)
            for *_, lat, lng, km in live_rows if km is not None
        ]
        print(f"DB distance comparison: {len(live_errors)} courts, "
              f"max error {max(live_errors, default=0):.2f} m")
        checks = {
            "fixture distances agree within current 10 m rounding": max(errors) <= 5.01,
            "missing coordinates yield null and sort last": by_id[8][10] is None and rows[-1][0] == 8,
            "DB distances agree within current 10 m rounding": (
                len(live_rows) == total and len(live_errors) == total - missing
                and bool(live_errors) and max(live_errors) <= 5.01
            ),
            "controlled precision within 1 m": max(errors) <= 1,
            "closest of two distinct points sorts first": near_order == [4, 3],
            "one-kilometer radius excludes outside point": 5 in within_radius and 6 not in within_radius,
            "no courts matching the approximate seed": matching == 0,
        }
        for label, passed in checks.items():
            print(f"{'PASS' if passed else 'FAIL'} {label}")
        return 0 if all(checks.values()) else 1
    finally:
        conn.close()


if __name__ == "__main__":
    raise SystemExit(main())
