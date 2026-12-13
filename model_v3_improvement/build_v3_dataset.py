"""
Ghiza-o-Sehat Model V3 — Standalone Leakage-Free Dataset Builder.

IMPORTANT:
- This script NEVER modifies any existing project files, V1/V2 models, or original dataset folders.
- All source folders are read-only.
- Outputs are written to a BRAND-NEW folder (default: C:\\Users\\DELL\\Downloads\\ghiza_v3_split)
  plus summary reports inside model_v3_improvement/reports/.

What V3 improves over V2:
1. Pulls ALL unused matching images from izbaiman/food-images (e.g. kadhi_pakoda, Beef Kufta,
   chicken_Tandory, extra chicken_tikka/chapati/naan/biryani/jalebi/dal_tadka/chana_masala).
2. Automatically ingests ANY extra Kaggle or custom phone-photo datasets dropped into
   `model_v3_improvement/extra_datasets/` using flexible alias matching.
3. Optional 37th `not_food` class if you place non-food photos in
   `model_v3_improvement/extra_datasets/not_food/`.
4. Strict quality gate (min side >= 120px, RGB normalization, corruption & barcode filtering).
5. Cross-class quarantine (exact MD5 + perceptual dHash Hamming <= 4) AND group-aware
   zero-leakage 70/15/15 split with guaranteed clean non-augmented validation & test sets.
6. Balanced cap per class so dominant classes don't drown out smaller classes.

Usage:
    python model_v3_improvement/build_v3_dataset.py
    python model_v3_improvement/build_v3_dataset.py --output-dir C:\\Users\\DELL\\Downloads\\ghiza_v3_split --max-per-class 450
    python model_v3_improvement/build_v3_dataset.py --no-zip
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import json
import os
import random
import re
import shutil
import zipfile
from collections import Counter, defaultdict
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageDraw, UnidentifiedImageError

SCRIPT_DIR = Path(__file__).resolve().parent
CONFIG_PATH = SCRIPT_DIR / "dataset_v3_sources.json"
REPORTS_DIR = SCRIPT_DIR / "reports"

SEED = 42
MIN_SIDE_PX = 120
NEAR_DUP_HAMMING = 4
IMG_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".bmp", ".gif", ".tiff", ".tif", ".jfif"}
AUG_REGEX = re.compile(r"_aug(?:\d+)?(?:_[a-f0-9]+)?$", re.IGNORECASE)
_BAND_SPECS = ((0, 13), (13, 13), (26, 13), (39, 13), (52, 12))


@dataclass
class ImageRecord:
    canonical_class: str
    dataset: str
    source_folder: str
    path: Path
    base_stem: str
    is_aug: bool
    md5: str
    dhash_int: int
    width: int
    height: int
    orig_mode: str

    @property
    def area(self) -> int:
        return self.width * self.height

    @property
    def raw_group_key(self) -> str:
        return f"{self.dataset}:{self.source_folder}:{self.base_stem}"


def normalize_key(name: str) -> str:
    return re.sub(r"[\s\-]+", "_", name.strip().lower()).strip("_")


def compute_dhash_int(img: Image.Image) -> int:
    gray = img.convert("L").resize((9, 8), Image.Resampling.BILINEAR)
    px = list(gray.get_flattened_data()) if hasattr(gray, "get_flattened_data") else list(gray.getdata())
    bits = 0
    for row in range(8):
        row_px = px[row * 9 : (row + 1) * 9]
        for col in range(8):
            bits = (bits << 1) | (1 if row_px[col] > row_px[col + 1] else 0)
    return bits


def hamming(a: int, b: int) -> int:
    return (a ^ b).bit_count()


def to_rgb(img: Image.Image) -> Image.Image:
    if img.mode == "RGB":
        return img
    if img.mode in ("RGBA", "LA") or (img.mode == "P" and "transparency" in img.info):
        rgba = img.convert("RGBA")
        bg = Image.new("RGB", rgba.size, (255, 255, 255))
        bg.paste(rgba, mask=rgba.split()[3])
        return bg
    return img.convert("RGB")


def parse_aug_info(stem: str) -> tuple[str, bool]:
    if AUG_REGEX.search(stem):
        base = re.split(r"_aug", stem, maxsplit=1, flags=re.IGNORECASE)[0]
        return base.lower(), True
    return stem.lower(), False


def find_near_dup_pairs(records: list[ImageRecord], max_dist: int = NEAR_DUP_HAMMING) -> list[tuple[int, int]]:
    buckets: list[dict[int, list[int]]] = [defaultdict(list) for _ in _BAND_SPECS]
    for i, rec in enumerate(records):
        h = rec.dhash_int
        for b_idx, (shift, width) in enumerate(_BAND_SPECS):
            mask = (1 << width) - 1
            buckets[b_idx][(h >> shift) & mask].append(i)

    seen_pairs: set[tuple[int, int]] = set()
    matches: list[tuple[int, int]] = []
    for band in buckets:
        for indices in band.values():
            if len(indices) < 2:
                continue
            for idx_a in range(len(indices)):
                i = indices[idx_a]
                hi = records[i].dhash_int
                for idx_b in range(idx_a + 1, len(indices)):
                    j = indices[idx_b]
                    pair = (i, j) if i < j else (j, i)
                    if pair in seen_pairs:
                        continue
                    seen_pairs.add(pair)
                    if hamming(hi, records[j].dhash_int) <= max_dist:
                        matches.append(pair)
    return matches


def group_class_records(records: list[ImageRecord]) -> list[list[ImageRecord]]:
    parent = list(range(len(records)))

    def find(x: int) -> int:
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x

    def union(a: int, b: int) -> None:
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[rb] = ra

    by_raw_group: dict[str, int] = {}
    for i, rec in enumerate(records):
        if rec.raw_group_key in by_raw_group:
            union(i, by_raw_group[rec.raw_group_key])
        else:
            by_raw_group[rec.raw_group_key] = i

    for i, j in find_near_dup_pairs(records, NEAR_DUP_HAMMING):
        union(i, j)

    grouped: dict[int, list[ImageRecord]] = defaultdict(list)
    for i, rec in enumerate(records):
        grouped[find(i)].append(rec)
    return list(grouped.values())


def cap_groups_preferring_originals(
    groups: list[list[ImageRecord]],
    max_images: int,
    rng: random.Random,
) -> tuple[list[list[ImageRecord]], int]:
    total = sum(len(g) for g in groups)
    if total <= max_images:
        return groups, 0

    orig_groups = [g for g in groups if any(not r.is_aug for r in g)]
    aug_only = [g for g in groups if all(r.is_aug for r in g)]
    rng.shuffle(orig_groups)
    rng.shuffle(aug_only)

    selected: list[list[ImageRecord]] = []
    running = 0
    for grp in orig_groups + aug_only:
        if running >= max_images:
            break
        selected.append(grp)
        running += len(grp)

    return selected, total - sum(len(g) for g in selected)


def discover_extra_folders(extra_root: Path, alias_map: dict[str, list[str]]) -> dict[str, list[Path]]:
    """Walk extra_datasets/ and match any subfolder whose normalized name matches a canonical class or alias."""
    reverse_lookup: dict[str, str] = {}
    for canonical, aliases in alias_map.items():
        reverse_lookup[normalize_key(canonical)] = canonical
        for a in aliases:
            reverse_lookup[normalize_key(a)] = canonical
    reverse_lookup["not_food"] = "not_food"
    reverse_lookup["non_food"] = "not_food"

    found: dict[str, list[Path]] = defaultdict(list)
    if not extra_root.exists():
        return found

    for dp, _, fns in os.walk(extra_root):
        if ".ipynb_checkpoints" in dp:
            continue
        has_images = any(Path(f).suffix.lower() in IMG_EXTS for f in fns)
        if not has_images:
            continue
        folder_path = Path(dp)
        key = normalize_key(folder_path.name)
        if key in reverse_lookup:
            found[reverse_lookup[key]].append(folder_path)
    return found


def scan_folder(
    src_dir: Path,
    canonical_cls: str,
    ds_key: str,
    raw_folder: str,
    drops: Counter,
    mode_conversions: Counter,
) -> list[ImageRecord]:
    records: list[ImageRecord] = []
    if not src_dir.exists():
        return records

    for dirpath, _, filenames in os.walk(src_dir):
        if ".ipynb_checkpoints" in dirpath:
            continue
        for fname in sorted(filenames):
            fpath = Path(dirpath) / fname
            if fpath.suffix.lower() not in IMG_EXTS:
                drops["non_image"] += 1
                continue
            if "barcodeservlet" in fname.lower():
                drops["barcode_junk"] += 1
                continue
            try:
                if fpath.stat().st_size == 0:
                    drops["zero_byte"] += 1
                    continue
                raw_bytes = fpath.read_bytes()
                md5_hex = hashlib.md5(raw_bytes).hexdigest()
                with Image.open(fpath) as im:
                    im.load()
                    w, h = im.size
                    orig_mode = im.mode
                    if min(w, h) < MIN_SIDE_PX:
                        drops[f"tiny_lt{MIN_SIDE_PX}px"] += 1
                        continue
                    dh_int = compute_dhash_int(im)
            except (UnidentifiedImageError, OSError, ValueError):
                drops["corrupted"] += 1
                continue

            if orig_mode != "RGB":
                mode_conversions[orig_mode] += 1

            base_stem, is_aug = parse_aug_info(fpath.stem)
            records.append(
                ImageRecord(
                    canonical_class=canonical_cls,
                    dataset=ds_key,
                    source_folder=raw_folder,
                    path=fpath,
                    base_stem=base_stem,
                    is_aug=is_aug,
                    md5=md5_hex,
                    dhash_int=dh_int,
                    width=w,
                    height=h,
                    orig_mode=orig_mode,
                )
            )
    return records


def write_spot_check_grid(image_paths: list[Path], out_file: Path, max_thumbs: int = 25) -> None:
    if not image_paths:
        return
    sample = image_paths[:max_thumbs]
    cols = 5
    rows = (len(sample) + cols - 1) // cols
    cell = 150
    label_h = 18
    canvas = Image.new("RGB", (cols * cell, rows * (cell + label_h)), (245, 245, 245))
    draw = ImageDraw.Draw(canvas)

    for idx, p in enumerate(sample):
        r, c = divmod(idx, cols)
        x0, y0 = c * cell, r * (cell + label_h)
        with Image.open(p) as im:
            thumb = to_rgb(im).resize((cell - 6, cell - 6), Image.Resampling.BILINEAR)
        canvas.paste(thumb, (x0 + 3, y0 + 3))
        draw.text((x0 + 4, y0 + cell), p.name[:22], fill=(20, 20, 20))

    canvas.save(out_file, format="JPEG", quality=85)


def main() -> None:
    parser = argparse.ArgumentParser(description="Build Ghiza-o-Sehat V3 Leakage-Free Dataset")
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=Path(r"C:\Users\DELL\Downloads\ghiza_v3_split"),
        help="Destination folder for brand-new V3 train/val/test split (never overwrites V2).",
    )
    parser.add_argument(
        "--max-per-class",
        type=int,
        default=450,
        help="Maximum total images kept per class before 70/15/15 splitting (default: 450).",
    )
    parser.add_argument(
        "--no-zip",
        action="store_true",
        help="Skip creating the .zip archive.",
    )
    args = parser.parse_args()

    cfg = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
    datasets = {k: Path(v) for k, v in cfg["default_sources"].items()}
    class_sources: dict[str, list[list[str]]] = cfg["class_sources"]
    extra_dir = SCRIPT_DIR / cfg.get("extra_datasets_dir", "extra_datasets")
    extra_dir.mkdir(parents=True, exist_ok=True)
    extra_matches = discover_extra_folders(extra_dir, cfg.get("extra_folder_aliases", {}))

    output_dir: Path = args.output_dir
    output_zip = output_dir.with_suffix(".zip")
    audit_dir = output_dir.parent / f"{output_dir.name}_audit"

    rng = random.Random(SEED)
    drops = Counter()
    mode_conversions = Counter()
    source_contributions: dict[str, Counter] = defaultdict(Counter)
    all_records: list[ImageRecord] = []

    active_classes = sorted(class_sources.keys())
    if "not_food" in extra_matches and extra_matches["not_food"]:
        active_classes.append("not_food")
        active_classes.sort()

    print(f"1. Scanning {len(active_classes)} classes across SMF + GV2 + izbaiman/food-images + extra_datasets/...")
    for canonical_cls in active_classes:
        for ds_key, raw_folder in class_sources.get(canonical_cls, []):
            base = datasets.get(ds_key)
            if base is None:
                continue
            src_dir = base / raw_folder
            if not src_dir.exists():
                print(f"   [WARN] Missing optional source folder: {src_dir}")
                continue
            recs = scan_folder(src_dir, canonical_cls, ds_key, raw_folder, drops, mode_conversions)
            all_records.extend(recs)
            source_contributions[canonical_cls][ds_key] += len(recs)

        for extra_folder in extra_matches.get(canonical_cls, []):
            rel_tag = extra_folder.relative_to(extra_dir).as_posix()
            recs = scan_folder(extra_folder, canonical_cls, "EXTRA", rel_tag, drops, mode_conversions)
            all_records.extend(recs)
            source_contributions[canonical_cls]["EXTRA"] += len(recs)

    print(f"   Valid candidate images after quality filter (>= {MIN_SIDE_PX}px): {len(all_records)}")

    # 2. Cross-class quarantine (exact MD5 + perceptual dHash Hamming <= 4)
    md5_to_classes: dict[str, set[str]] = defaultdict(set)
    for rec in all_records:
        md5_to_classes[rec.md5].add(rec.canonical_class)

    quarantined_idx: set[int] = set()
    quarantine_entries: list[dict] = []

    for i, rec in enumerate(all_records):
        if len(md5_to_classes[rec.md5]) > 1:
            quarantined_idx.add(i)
            quarantine_entries.append({
                "reason": "cross_class_md5",
                "class": rec.canonical_class,
                "other_classes": sorted(md5_to_classes[rec.md5] - {rec.canonical_class}),
                "path": str(rec.path),
            })

    for i, j in find_near_dup_pairs(all_records, NEAR_DUP_HAMMING):
        if all_records[i].canonical_class != all_records[j].canonical_class:
            for idx, other_cls in ((i, all_records[j].canonical_class), (j, all_records[i].canonical_class)):
                if idx not in quarantined_idx:
                    quarantined_idx.add(idx)
                    quarantine_entries.append({
                        "reason": f"cross_class_dhash_le{NEAR_DUP_HAMMING}",
                        "class": all_records[idx].canonical_class,
                        "other_classes": [other_cls],
                        "path": str(all_records[idx].path),
                    })

    drops["cross_class_quarantined"] = len(quarantined_idx)
    filtered_records = [rec for i, rec in enumerate(all_records) if i not in quarantined_idx]

    # 3. Within-class exact MD5 deduplication (prefer original non-_aug, then largest pixel area)
    by_class: dict[str, list[ImageRecord]] = defaultdict(list)
    for rec in filtered_records:
        by_class[rec.canonical_class].append(rec)

    deduped_by_class: dict[str, list[ImageRecord]] = {}
    for cls_name, recs in by_class.items():
        by_md5: dict[str, list[ImageRecord]] = defaultdict(list)
        for r in recs:
            by_md5[r.md5].append(r)
        kept: list[ImageRecord] = []
        for md5_recs in by_md5.values():
            md5_recs.sort(key=lambda r: (r.is_aug, -r.area, str(r.path)))
            kept.append(md5_recs[0])
            drops["within_class_md5_dup"] += len(md5_recs) - 1
        deduped_by_class[cls_name] = kept

    # 4. Create brand-new V3 output directories
    for d in (output_dir, audit_dir):
        if d.exists():
            shutil.rmtree(d)
    for split in ("train", "val", "test"):
        for cls_name in active_classes:
            (output_dir / split / cls_name).mkdir(parents=True, exist_ok=True)
    spot_dir = audit_dir / "spot_check_grids"
    spot_dir.mkdir(parents=True, exist_ok=True)
    REPORTS_DIR.mkdir(parents=True, exist_ok=True)

    # 5. Group-aware leakage-free 70/15/15 split
    print("2. Running group-aware 70/15/15 split and exporting clean RGB JPEGs...")
    split_counts: dict[str, dict[str, int]] = {}
    split_md5s: dict[str, set[str]] = {"train": set(), "val": set(), "test": set()}
    split_dhashes: dict[str, set[int]] = {"train": set(), "val": set(), "test": set()}
    split_groups: dict[str, set[str]] = {"train": set(), "val": set(), "test": set()}

    for cls_name in active_classes:
        recs = deduped_by_class.get(cls_name, [])
        groups = group_class_records(recs)
        groups, capped = cap_groups_preferring_originals(groups, args.max_per_class, rng)
        if capped:
            drops[f"{cls_name}_cap_dropped"] += capped

        eligible = [g for g in groups if any(not r.is_aug for r in g)]
        aug_only = [g for g in groups if all(r.is_aug for r in g)]
        rng.shuffle(eligible)
        rng.shuffle(aug_only)

        total_groups = len(groups)
        target_val = max(1, round(total_groups * 0.15))
        target_test = max(1, round(total_groups * 0.15))
        max_eval_each = max(1, (len(eligible) - 1) // 3) if len(eligible) >= 4 else 1
        n_val = min(target_val, max_eval_each)
        n_test = min(target_test, max_eval_each)

        val_groups = eligible[:n_val]
        test_groups = eligible[n_val : n_val + n_test]
        train_groups = eligible[n_val + n_test :] + aug_only

        cls_split_counts = {
            "train": 0,
            "val": 0,
            "test": 0,
            "groups_total": total_groups,
            "unique_non_aug_groups": len(eligible),
            "needs_more_data": int(len(eligible) < 120),
        }
        exported_val_paths: list[Path] = []

        for split_name, grp_list in (("train", train_groups), ("val", val_groups), ("test", test_groups)):
            idx = 0
            for grp in grp_list:
                if split_name in ("val", "test"):
                    non_aug_recs = [r for r in grp if not r.is_aug]
                    non_aug_recs.sort(key=lambda r: (-r.area, str(r.path)))
                    to_export = [non_aug_recs[0]]
                    drops["val_test_discarded_siblings"] += len(grp) - 1
                else:
                    grp_sorted = sorted(grp, key=lambda r: (r.is_aug, -r.area, str(r.path)))
                    to_export = []
                    for r in grp_sorted:
                        if any(hamming(r.dhash_int, kept.dhash_int) <= NEAR_DUP_HAMMING for kept in to_export):
                            drops["within_class_near_dup"] += 1
                        else:
                            to_export.append(r)

                for rec in to_export:
                    idx += 1
                    aug_tag = "_aug" if rec.is_aug else ""
                    out_name = f"{cls_name}_{idx:04d}_{rec.dataset.lower()}{aug_tag}.jpg"
                    out_path = output_dir / split_name / cls_name / out_name
                    with Image.open(rec.path) as im:
                        rgb = to_rgb(im)
                        rgb.save(out_path, format="JPEG", quality=92, optimize=True)

                    if split_name == "val":
                        exported_val_paths.append(out_path)

                    cls_split_counts[split_name] += 1
                    split_md5s[split_name].add(rec.md5)
                    split_dhashes[split_name].add(rec.dhash_int)
                    split_groups[split_name].add(f"{cls_name}|{rec.raw_group_key}")

        train_originals = sorted([p for p in (output_dir / "train" / cls_name).glob("*.jpg") if "_aug" not in p.stem])
        write_spot_check_grid((exported_val_paths + train_originals)[:25], spot_dir / f"{cls_name}.jpg")
        split_counts[cls_name] = cls_split_counts

    # 6. Zero-leakage verification
    print("3. Verifying zero-leakage across train / val / test...")
    for a, b in (("train", "val"), ("train", "test"), ("val", "test")):
        assert split_md5s[a].isdisjoint(split_md5s[b]), f"MD5 leakage between {a} and {b}!"
        assert split_dhashes[a].isdisjoint(split_dhashes[b]), f"dHash leakage between {a} and {b}!"
        assert split_groups[a].isdisjoint(split_groups[b]), f"Source-group leakage between {a} and {b}!"

    for split_name in ("val", "test"):
        aug_files = [p.name for p in (output_dir / split_name).rglob("*.jpg") if "_aug" in p.stem.lower()]
        assert not aug_files, f"Found _aug files in {split_name}: {aug_files[:5]}"

    (output_dir / "food_classes_v3.json").write_text(json.dumps(active_classes, indent=2), encoding="utf-8")

    totals = {split: sum(c[split] for c in split_counts.values()) for split in ("train", "val", "test")}
    manifest = {
        "version": "v3",
        "seed": SEED,
        "min_side_px": MIN_SIDE_PX,
        "max_per_class": args.max_per_class,
        "num_classes": len(active_classes),
        "classes": active_classes,
        "output_dir": str(output_dir),
        "output_zip": str(output_zip) if not args.no_zip else None,
        "totals": {**totals, "grand_total": sum(totals.values())},
        "drops": dict(drops),
        "non_rgb_converted_to_rgb": dict(mode_conversions),
        "zero_leakage_verified": True,
        "source_raw_counts": {k: dict(v) for k, v in sorted(source_contributions.items())},
        "per_class": split_counts,
    }

    manifest_json = json.dumps(manifest, indent=2)
    (output_dir / "dataset_manifest_v3.json").write_text(manifest_json, encoding="utf-8")
    (REPORTS_DIR / "dataset_manifest_v3.json").write_text(manifest_json, encoding="utf-8")
    (audit_dir / "quarantine_report_v3.json").write_text(
        json.dumps({"count": len(quarantine_entries), "items": quarantine_entries}, indent=2),
        encoding="utf-8",
    )

    # Write CSV report for easy viewing / FYP documentation
    csv_path = REPORTS_DIR / "v3_class_summary.csv"
    with csv_path.open("w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow(["class", "train", "val", "test", "total", "unique_non_aug_groups", "recommended_extra_photos"])
        for cls_name in active_classes:
            c = split_counts[cls_name]
            tot = c["train"] + c["val"] + c["test"]
            gap = max(0, 250 - c["unique_non_aug_groups"])
            writer.writerow([cls_name, c["train"], c["val"], c["test"], tot, c["unique_non_aug_groups"], gap])

    if not args.no_zip:
        print(f"4. Packaging {output_zip} ...")
        if output_zip.exists():
            output_zip.unlink()
        zip_count = 0
        with zipfile.ZipFile(output_zip, "w", compression=zipfile.ZIP_STORED) as zf:
            for dp, _, fns in os.walk(output_dir):
                for fn in sorted(fns):
                    fp = Path(dp) / fn
                    rel = fp.relative_to(output_dir)
                    zf.write(fp, rel.as_posix())
                    zip_count += 1
        zip_mb = output_zip.stat().st_size / (1024 * 1024)
        print(f"   Zip ready: {output_zip} ({zip_count} files, {zip_mb:.1f} MB)")

    print("\n=== GHIZA-O-SEHAT V3 DATASET SUMMARY ===")
    print(f"Output Dir : {output_dir}")
    print(f"Audit Dir  : {audit_dir}")
    print(f"CSV Report : {csv_path}")
    print(f"Totals     : train={totals['train']} | val={totals['val']} | test={totals['test']} | ALL={sum(totals.values())}")
    print("Drops      :", dict(drops))
    print(f"\n{'Class':20s} {'Train':>6s} {'Val':>5s} {'Test':>5s} {'Total':>6s} {'UniqueOrig':>11s} {'GapTo250':>9s}")
    print("-" * 68)
    for cls_name in active_classes:
        c = split_counts[cls_name]
        tot = c["train"] + c["val"] + c["test"]
        gap = max(0, 250 - c["unique_non_aug_groups"])
        print(
            f"{cls_name:20s} {c['train']:6d} {c['val']:5d} {c['test']:5d} {tot:6d} {c['unique_non_aug_groups']:11d} {gap:9d}"
        )
    print("\nALL ZERO-LEAKAGE V3 ASSERTIONS PASSED!")


if __name__ == "__main__":
    main()
