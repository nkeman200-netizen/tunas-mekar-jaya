#!/usr/bin/env python3
"""Seeder API idempoten Tunas Mekar Jaya dengan foto produk real dari Wikimedia Commons."""

from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
from typing import Any

DEFAULT_API_BASE = "http://127.0.0.1:8085/api/v1"
DEFAULT_OWNER_EMAIL = "owner@tunasmekarjaya.local"
USER_AGENT = "TunasMekarJayaSeeder/1.0 (+https://tmj-api.sofyan.app)"
MAX_IMAGE_BYTES = 2 * 1024 * 1024  # Sesuai batas LocalProductImageStorage::MAX_BYTES

CATEGORIES: list[tuple[str, str]] = [
    (
        "Tanaman Hias Daun",
        "Koleksi tanaman hias daun indoor dan outdoor segar pilihan kios.",
    ),
    (
        "Bunga Potong",
        "Rangkaian bunga potong & anggrek segar untuk hadiah dan dekorasi ruangan.",
    ),
    (
        "Media Tanam, Pupuk & Pot",
        "Perlengkapan berkebun, media tanam organik, pupuk, dan pot.",
    ),
]

PRODUCTS: list[dict[str, Any]] = [
    {
        "cat": "Tanaman Hias Daun",
        "name": "Monstera Deliciosa Pot 20cm",
        "description": (
            "Tanaman hias daun tropis berdaun sobek alami, sehat, dan berakar mapan "
            "siap pajang di ruang tamu."
        ),
        "price": 145000,
        "stock": 12,
        "weight_grams": 1200,
        "pot_size": "Pot 20 cm",
        "leaf_condition": "5-7 helai daun segar hijau pekat",
        "growing_medium": "Sekam bakar, cocopeat, andam",
        "care_tips": "Letakkan di cahaya terang tidak langsung, siram 2-3 kali seminggu.",
        "butuh_kemasan_protektif": True,
        "img": "https://commons.wikimedia.org/wiki/Special:FilePath/Monstera_deliciosa2.jpg?width=900",
    },
    {
        "cat": "Tanaman Hias Daun",
        "name": "Sansevieria Lidah Mertua Pot Minimalis",
        "description": (
            "Tanaman penyaring udara alami yang sangat tangguh untuk pemula, tahan "
            "ruangan ber-AC dan minim cahaya."
        ),
        "price": 65000,
        "stock": 20,
        "weight_grams": 900,
        "pot_size": "Pot 15 cm",
        "leaf_condition": "Daun tegak kokoh bebas bercak",
        "growing_medium": "Sekam bakar, pasir malang, kompos",
        "care_tips": "Siram 1 kali seminggu saat media tanam benar-benar kering.",
        "butuh_kemasan_protektif": True,
        "img": "https://commons.wikimedia.org/wiki/Special:FilePath/Snake_plant.jpg?width=900",
    },
    {
        "cat": "Tanaman Hias Daun",
        "name": "Aglaonema Sri Rejeki Pot Dekoratif",
        "description": (
            "Aglaonema rimbun berdaun corak cerah yang cocok sebagai tanaman meja "
            "atau hadiah pembukaan toko."
        ),
        "price": 115000,
        "stock": 15,
        "weight_grams": 1000,
        "pot_size": "Pot 17 cm",
        "leaf_condition": "Rimbun 8-10 daun segar mengkilap",
        "growing_medium": "Sekam fermentasi, cocopeat, humus bambu",
        "care_tips": "Hindari sinar matahari terik langsung; jaga kelembapan media.",
        "butuh_kemasan_protektif": True,
        "img": "https://commons.wikimedia.org/wiki/Special:FilePath/Aglaonema_dalam_pot.jpg?width=900",
    },
    {
        "cat": "Tanaman Hias Daun",
        "name": "Peace Lily (Spathiphyllum) Pembersih Udara",
        "description": (
            "Tanaman indoor elegan dengan bunga putih bersih yang membantu menjaga "
            "kesegaran udara ruangan."
        ),
        "price": 85000,
        "stock": 14,
        "weight_grams": 950,
        "pot_size": "Pot 17 cm",
        "leaf_condition": "Daun hijau lebat dengan 2-3 kuntum bunga",
        "growing_medium": "Cocopeat, kompos organik, sekam bakar",
        "care_tips": "Siram rutin saat daun mulai sedikit turun; cocok di tempat teduh terang.",
        "butuh_kemasan_protektif": True,
        "img": "https://commons.wikimedia.org/wiki/Special:FilePath/Peace_Lily_(Spathiphyllum_chopin).jpg?width=900",
    },
    {
        "cat": "Bunga Potong",
        "name": "Bouquet Mawar Putih Segar",
        "description": (
            "Rangkaian mawar putih segar pilihan dengan aksen floral elegan untuk "
            "momen spesial dan wisuda."
        ),
        "price": 120000,
        "stock": 10,
        "weight_grams": 600,
        "pot_size": None,
        "leaf_condition": "Kelopak mekar segar panen pagi",
        "growing_medium": "Floral foam lembap",
        "care_tips": "Jauhkan dari sinar matahari langsung dan semprot air halus setiap pagi.",
        "butuh_kemasan_protektif": True,
        "img": "https://commons.wikimedia.org/wiki/Special:FilePath/Bridal_bouquet_white_pink_rose_stephanotis.jpg?width=900",
    },
    {
        "cat": "Bunga Potong",
        "name": "Buket Mawar Merah Romantis",
        "description": (
            "Buket mawar merah cerah segar dirangkai rapi dengan daun pelengkap "
            "untuk kado ulang tahun atau anniversary."
        ),
        "price": 155000,
        "stock": 9,
        "weight_grams": 650,
        "pot_size": None,
        "leaf_condition": "Kuntum penuh segar batang kuat",
        "growing_medium": "Floral foam basah",
        "care_tips": "Potong miring ujung batang setiap 2 hari jika dipindahkan ke vas air.",
        "butuh_kemasan_protektif": True,
        "img": "https://commons.wikimedia.org/wiki/Special:FilePath/A_bouquet_of_red_roses.jpg?width=900",
    },
    {
        "cat": "Bunga Potong",
        "name": "Anggrek Bulan Putih (Phalaenopsis) Pot Keramik",
        "description": (
            "Anggrek Bulan dewasa siap berbunga mekar tahan hingga 2 bulan, dikemas "
            "ekstra aman untuk ekspedisi."
        ),
        "price": 195000,
        "stock": 7,
        "weight_grams": 1400,
        "pot_size": "Pot Keramik 18 cm",
        "leaf_condition": "4 daun tebal sehat + 1 tangkai mekar",
        "growing_medium": "Moss spagnum dan pakis cacah",
        "care_tips": "Siram akar secukupnya 2x seminggu; jangan menggenang di sela daun.",
        "butuh_kemasan_protektif": True,
        "img": "https://commons.wikimedia.org/wiki/Special:FilePath/Orchid_in_pot.jpg?width=900",
    },
    {
        "cat": "Media Tanam, Pupuk & Pot",
        "name": "Media Tanam Sekam Bakar Organik 5 Kg",
        "description": (
            "Media tanam poros siap pakai campuran sekam bakar steril, cocopeat, "
            "dan kompos organik kaya nutrisi."
        ),
        "price": 25000,
        "stock": 40,
        "weight_grams": 5000,
        "pot_size": None,
        "leaf_condition": None,
        "growing_medium": "Sekam bakar, cocopeat, kompos",
        "care_tips": "Langsung tuang ke pot; tambahkan pupuk organik tiap 1 bulan.",
        "butuh_kemasan_protektif": False,
        "img": "https://commons.wikimedia.org/wiki/Special:FilePath/Potting_soil.jpg?width=900",
    },
    {
        "cat": "Media Tanam, Pupuk & Pot",
        "name": "Pot Terakota Tanah Liat Klasik 20cm",
        "description": (
            "Pot gerabah terakota berpori alami yang membantu sirkulasi udara akar "
            "agar tanaman tidak mudah busuk akar."
        ),
        "price": 38000,
        "stock": 25,
        "weight_grams": 1500,
        "pot_size": "Diameter 20 cm",
        "leaf_condition": None,
        "growing_medium": None,
        "care_tips": "Rendam pot 10 menit sebelum repotting agar kelembapan seimbang.",
        "butuh_kemasan_protektif": True,
        "img": "https://commons.wikimedia.org/wiki/Special:FilePath/Flowerpot_1.jpg?width=900",
    },
    {
        "cat": "Media Tanam, Pupuk & Pot",
        "name": "Set Peralatan Berkebun Taman (3 Pcs)",
        "description": (
            "Set sekop mini, garpu tanah, dan cakar pembersih gulma dengan gagang "
            "ergonomis anti selip."
        ),
        "price": 55000,
        "stock": 18,
        "weight_grams": 550,
        "pot_size": None,
        "leaf_condition": None,
        "growing_medium": None,
        "care_tips": "Bilas dan keringkan mata besi setelah dipakai agar bebas karat.",
        "butuh_kemasan_protektif": False,
        "img": "https://commons.wikimedia.org/wiki/Special:FilePath/Garden_tools.jpg?width=900",
    },
]

VOUCHERS: list[dict[str, Any]] = [
    {
        "code": "PANEN20K",
        "name": "Potongan Panen Rp20.000",
        "description": "Diskon langsung Rp20.000 minimal belanja Rp100.000.",
        "discount_type": "fixed",
        "discount_value": 20000,
        "min_purchase": 100000,
        "quota": 100,
        "starts_at": "2026-12-01T00:00:00Z",
        "expires_at": "2027-12-31T23:59:59Z",
        "is_active": True,
    },
    {
        "code": "MEKAR15",
        "name": "Diskon Kolektor 15%",
        "description": "Diskon 15% maks. Rp35.000 minimal belanja Rp75.000.",
        "discount_type": "percentage",
        "discount_value": 15,
        "max_discount_amount": 35000,
        "min_purchase": 75000,
        "quota": 100,
        "starts_at": "2026-12-01T00:00:00Z",
        "expires_at": "2027-12-31T23:59:59Z",
        "is_active": True,
    },
]


def api_json(
    base_url: str,
    method: str,
    path: str,
    payload: dict[str, Any] | None = None,
    token: str | None = None,
) -> tuple[int, dict[str, Any]]:
    """Kirim permintaan REST JSON ke backend CodeIgniter 4 dan kembalikan (status, body)."""
    headers = {"Accept": "application/json"}
    data: bytes | None = None
    if payload is not None:
        data = json.dumps(payload).encode("utf-8")
        headers["Content-Type"] = "application/json"
    if token:
        headers["Authorization"] = f"Bearer {token}"

    req = urllib.request.Request(
        f"{base_url}{path}", data=data, headers=headers, method=method
    )
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            return resp.status, json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        body = exc.read().decode("utf-8", errors="replace")
        try:
            return exc.code, json.loads(body)
        except json.JSONDecodeError:
            return exc.code, {"message": body}


def detect_image_extension(raw: bytes) -> str:
    """Validasi magic bytes gambar agar hanya JPEG/PNG/WebP di bawah 2 MB yang diunggah."""
    if not raw or len(raw) > MAX_IMAGE_BYTES:
        raise ValueError(f"Ukuran gambar ({len(raw)} bytes) kosong atau melebihi 2 MB.")
    if raw.startswith(b"\xff\xd8\xff"):
        return ".jpg"
    if raw.startswith(b"\x89PNG\r\n\x1a\n"):
        return ".png"
    if len(raw) >= 12 and raw[:4] == b"RIFF" and raw[8:12] == b"WEBP":
        return ".webp"
    raise ValueError("Berkas yang diunduh bukan gambar JPEG/PNG/WebP yang valid.")


def download_and_upload_image(
    base_url: str, product_id: int, img_url: str, token: str
) -> dict[str, Any]:
    """Unduh foto dari sumber real dan unggah ke endpoint multipart produk admin."""
    req = urllib.request.Request(img_url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=30) as resp:
        raw = resp.read()

    ext = detect_image_extension(raw)
    with tempfile.NamedTemporaryFile(suffix=ext, delete=False) as tmp:
        tmp.write(raw)
        tmp_path = tmp.name

    try:
        out = subprocess.check_output(
            [
                "curl",
                "-sS",
                "-f",
                "-X",
                "POST",
                f"{base_url}/admin/products/{product_id}/images",
                "-H",
                f"Authorization: Bearer {token}",
                "-F",
                f"image=@{tmp_path}",
                "-F",
                "is_primary=true",
            ]
        )
        return json.loads(out.decode("utf-8"))
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)


def ensure_categories(base_url: str, token: str) -> dict[str, int]:
    """Pastikan kategori standar tersedia dan kembalikan peta nama -> id."""
    st, cat_res = api_json(base_url, "GET", "/admin/categories", token=token)
    if st != 200:
        raise RuntimeError(f"Gagal memuat kategori ({st}): {cat_res}")

    cat_map: dict[str, int] = {
        c["name"]: int(c["id"]) for c in (cat_res.get("data") or [])
    }
    for name, desc in CATEGORIES:
        if name in cat_map:
            continue
        c_status, created = api_json(
            base_url,
            "POST",
            "/admin/categories",
            {"name": name, "description": desc, "is_active": True},
            token=token,
        )
        if c_status not in (200, 201):
            raise RuntimeError(f"Gagal membuat kategori '{name}' ({c_status}): {created}")
        cat_map[name] = int(created["data"]["id"])
        print(f"[OK] Kategori dibuat: {name}")
    return cat_map


def ensure_products_and_images(
    base_url: str, token: str, cat_map: dict[str, int]
) -> int:
    """Buat produk jika belum ada dan pastikan memiliki foto terunggah di /uploads/products/."""
    st, existing_res = api_json(
        base_url, "GET", "/admin/products?per_page=50&status=all", token=token
    )
    if st != 200:
        raise RuntimeError(f"Gagal memuat daftar produk ({st}): {existing_res}")

    existing_by_name = {
        p["name"]: p for p in (existing_res.get("data") or [])
    }
    warnings = 0

    for item in PRODUCTS:
        product = existing_by_name.get(item["name"])
        if product is None:
            payload = {
                "category_id": cat_map[item["cat"]],
                "name": item["name"],
                "description": item["description"],
                "price": item["price"],
                "stock": item["stock"],
                "weight_grams": item["weight_grams"],
                "pot_size": item["pot_size"],
                "leaf_condition": item["leaf_condition"],
                "growing_medium": item["growing_medium"],
                "care_tips": item["care_tips"],
                "butuh_kemasan_protektif": item["butuh_kemasan_protektif"],
                "is_active": True,
            }
            p_status, created = api_json(
                base_url, "POST", "/admin/products", payload, token=token
            )
            if p_status != 201:
                print(f"[ERR] Gagal buat {item['name']} ({p_status}): {created}")
                warnings += 1
                continue
            product = created["data"]
            print(f"[OK] Produk dibuat: {item['name']} (ID {product['id']})")
        else:
            print(f"[SKIP] Produk sudah ada: {item['name']} (ID {product['id']})")

        imgs = product.get("images") or []
        has_uploaded = any(
            str(img.get("image_url", "")).startswith("/uploads/products/")
            for img in imgs
        )
        if not has_uploaded:
            try:
                uploaded = download_and_upload_image(
                    base_url, int(product["id"]), item["img"], token
                )
                print(f"   -> Foto real diunggah: {uploaded['data']['image_url']}")
            except Exception as exc:  # noqa: BLE001
                print(f"   -> [WARN] Gagal unggah foto {item['name']}: {exc}")
                warnings += 1

    return warnings


def ensure_vouchers(base_url: str, token: str) -> None:
    """Buat voucher demo jika belum terdaftar."""
    for voucher in VOUCHERS:
        st, _ = api_json(
            base_url, "POST", "/admin/owner/vouchers", voucher, token=token
        )
        print(f"[VOUCHER] {voucher['code']} -> HTTP {st}")


def main() -> int:
    base_url = os.environ.get("API_BASE_URL", DEFAULT_API_BASE).rstrip("/")
    owner_email = os.environ.get("TMJ_OWNER_EMAIL", DEFAULT_OWNER_EMAIL)
    owner_pass = os.environ.get("TMJ_OWNER_PASS", "")
    tester_pass = os.environ.get("TMJ_TESTER_PASS", "PasswordTest123!")

    if not owner_pass:
        print(
            "Error: set TMJ_OWNER_PASS terlebih dahulu, misal:\n"
            "  TMJ_OWNER_PASS='PasswordSeederKamu' python3 scripts/seed_demo_real.py",
            file=sys.stderr,
        )
        return 1

    st, login_res = api_json(
        base_url,
        "POST",
        "/auth/login",
        {"email": owner_email, "password": owner_pass},
    )
    if st != 200:
        print(f"Login Owner gagal ({st}): {login_res}", file=sys.stderr)
        return 1

    token = login_res["data"]["access_token"]
    print(f"[OK] Login Owner ({owner_email}) berhasil ke {base_url}.")

    c_status, _ = api_json(
        base_url,
        "POST",
        "/auth/register",
        {
            "name": "Rina Tester",
            "email": "rina.tester@example.com",
            "password": tester_pass,
            "phone": "6281234567890",
        },
    )
    print(f"[INFO] Register Customer tester (rina.tester@example.com) -> HTTP {c_status}")

    cat_map = ensure_categories(base_url, token)
    warnings = ensure_products_and_images(base_url, token, cat_map)
    ensure_vouchers(base_url, token)

    print(f"Selesai. Jumlah peringatan: {warnings}")
    return 0 if warnings == 0 else 2


if __name__ == "__main__":
    raise SystemExit(main())
