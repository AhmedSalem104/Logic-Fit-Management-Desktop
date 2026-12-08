"""Build a provenance-aware local media manifest for the training catalog.

This script reads the installed user's SQLite database read-only. With
--download it fetches only the source images selected by exact/curated matches
and renders licensed BodyParts3D anatomy maps. It never writes the app database.
"""

from __future__ import annotations

import argparse
import concurrent.futures
import hashlib
import json
import pathlib
import re
import sqlite3
import time
import unicodedata
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]
TMP = ROOT / "tmp" / "training-media-import"
EXERCISES = TMP / "exercise-import-manifest.json"
FREE_EXERCISE_CATALOG = TMP / "free-exercise-db-exercises.json"
REPDB_CATALOG = TMP / "repdb-exercises.json"
ATLAS = TMP / "ingredient-atlas-metadata.jsonl"
CULINARY = TMP / "culinary-catalog.json"
OUT = TMP / "source-images"
MANIFEST_OUT = TMP / "import-manifest.json"

FMA_TERMS = TMP / "bodyparts-isa.txt"
FMA_GROUPS = {
    "face": "FMA46751",
    "neck": "FMA9617",
    "shoulder": "FMA33531",
    "pectoral": "FMA37349",
    "trunk": "FMA58274",
    "abdomen": "FMA20278",
    "forearm": "FMA37371",
    "hand": "FMA37372",
    "pelvis": "FMA19086",
    "thigh": "FMA22424",
    "leg": "FMA65004",
    "foot": "FMA37369",
    "upper_limb": "FMA9621",
    "lower_limb": "FMA9622",
}

EXERCISE_LICENSES = {
    "free-exercise-db": {
        "source_name": "Free Exercise DB",
        "source_url": "https://github.com/yuhonas/free-exercise-db",
        "license_name": "Unlicense / public-domain dedication",
        "license_url": "https://github.com/yuhonas/free-exercise-db/blob/main/LICENSE.md",
        "credit": "Free Exercise DB (yuhonas/free-exercise-db)",
        "attribution_text": "Images supplied by Free Exercise DB under its Unlicense dedication.",
    },
    "RepDB": {
        "source_name": "RepDB",
        "source_url": "https://github.com/RepDB/exercise-dataset",
        "license_name": "RepDB Free Tier license (commercial in-app use with attribution)",
        "license_url": "https://github.com/RepDB/exercise-dataset/blob/main/LICENSE-DATA.md",
        "credit": "Exercise data by RepDB (repdb.co).",
        "attribution_text": "Exercise data by RepDB (repdb.co). Used inside Logic Fit under the free-tier in-app license.",
    },
    "MarvinNazari CC0": {
        "source_name": "Marvin Nazari exercise illustrations",
        "source_url": "https://github.com/MarvinNazari/exercise-images",
        "license_name": "CC0 1.0 Universal",
        "license_url": "https://creativecommons.org/publicdomain/zero/1.0/",
        "credit": "Marvin Nazari (CC0; AI-generated illustrations)",
        "attribution_text": "CC0 illustrative poses. AI-generated and not professional coaching or medical guidance.",
    },
}

# Only movement-equivalent names or explicitly disclosed equipment/pose
# variants are used. Near matches that could teach a different movement stay
# uncovered with a bilingual curation explanation.
CURATED_EXERCISE_ALIASES = {
    "Bench Press": ("RepDB", "Barbell Bench Press", "reference_variant"),
    "Pec Deck Fly": ("RepDB", "Pec Deck", None),
    "Neck Lateral Flexion": ("RepDB", "Isometric Neck Lateral Flexion", None),
    "Tibialis Raise": ("RepDB", "Kettlebell Tibialis Raise", "equipment_variant"),
    "Cable Overhead Extension": ("RepDB", "Cable Overhead Tricep Extension", None),
    "Wall Balls": ("RepDB", "Wall Ball", None),
    "One Arm Push Up": ("free-exercise-db", "Single-Arm Push-Up", None),
    "Pin Press": ("free-exercise-db", "Pin Presses", None),
    "Reverse Grip Bench Press": ("free-exercise-db", "Reverse Band Bench Press", "band_variant"),
    "Incline Cable Fly": ("free-exercise-db", "Incline Cable Flye", None),
    "Pseudo Planche Push Up": ("RepDB", "Pseudo Planche Push Ups", None),
    "Pull Ups": ("free-exercise-db", "Pullups", None),
    "Snatch Grip Deadlift": ("free-exercise-db", "Snatch Deadlift", "grip_variant"),
    "Paused Deadlift": ("RepDB", "Pause Deadlift", None),
    "Bradford Press": ("free-exercise-db", "Standing Bradford Press", None),
    "Behind Neck Press": ("RepDB", "Behind the Neck Press", None),
    "Reverse Grip Pushdown": ("free-exercise-db", "Reverse Grip Triceps Pushdown", None),
    "Single Arm Pushdown": ("RepDB", "Single Arm Tricep Pushdown", None),
    "Straight Arm Scapular Pulldown": ("free-exercise-db", "Straight-Arm Pulldown", "setup_variant"),
    "Cable External Rotation at 90 Degrees": ("RepDB", "Cable External Rotation", "arm_angle_variant"),
    "Cable Internal Rotation at 90 Degrees": ("free-exercise-db", "Cable Internal Rotation", "arm_angle_variant"),
    "Wide Grip Barbell Curl": ("free-exercise-db", "Wide-Grip Standing Barbell Curl", None),
    "Overhead Cable Tricep Extension": ("RepDB", "Cable Overhead Tricep Extension", None),
    "Dumbbell Pronation": ("free-exercise-db", "Dumbbell Lying Pronation", "body_position_variant"),
    "Dumbbell Supination": ("free-exercise-db", "Dumbbell Lying Supination", "body_position_variant"),
    "Finger Curl": ("free-exercise-db", "Finger Curls", None),
    "45 Degree Back Extension": ("RepDB", "Back Extension", "angle_variant"),
    "Sled Drag": ("free-exercise-db", "Sled Drag - Harness", None),
    "Neck Isometric Lateral Flexion": ("RepDB", "Isometric Neck Lateral Flexion", None),
    "Tricep Kickback": ("free-exercise-db", "Tricep Dumbbell Kickback", None),
    "Lunges": ("RepDB", "Lunge", None),
    "Walking Lunges": ("RepDB", "Walking Lunge", None),
    "Push Ups": ("free-exercise-db", "Pushups", None),
    "Ab Rollout": ("RepDB", "Ab Wheel Rollout", None),
    "Box Jumps": ("RepDB", "Box Jump", None),
}

PREP_WORDS = {
    "baked", "boiled", "broiled", "canned", "chopped", "cooked", "diced",
    "dried", "fresh", "fried", "frozen", "grilled", "lean", "pan", "poached",
    "raw", "roasted", "salted", "scrambled", "skinless", "sliced", "steamed",
    "unsalted", "whole", "boneless", "peeled", "powdered",
}


def normalize(value: str) -> str:
    value = unicodedata.normalize("NFKD", value).encode("ascii", "ignore").decode().lower()
    value = value.replace("&", " and ")
    value = re.sub(r"[^a-z0-9]+", " ", value)
    return re.sub(r"\s+", " ", value).strip()


def normalized_fma(value: str) -> str:
    words = normalize(value).split()
    return " ".join(word for word in words if word not in {"right", "left", "muscle", "of", "the"})


def ingredient_key(value: str, *, strip_prep: bool = False) -> str:
    value = normalize(value)
    if not strip_prep:
        return value
    return " ".join(word for word in value.split() if word not in PREP_WORDS)


def get_rows(db_path: pathlib.Path, table: str, columns: str):
    uri = f"file:{urllib.parse.quote(str(db_path.resolve()))}?mode=ro"
    with sqlite3.connect(uri, uri=True) as db:
        return db.execute(f"SELECT {columns} FROM {table}").fetchall()


def fma_index():
    result = {}
    for line in FMA_TERMS.read_text(encoding="utf-8").splitlines()[1:]:
        parts = line.split("\t")
        if len(parts) >= 3:
            result.setdefault(normalized_fma(parts[2]), parts[0])
    return result


def select_fma(muscle, index):
    name = muscle["name_en"] or ""
    key = normalized_fma(name)
    manual = {
        "chest": "FMA37349",
        "lats": index.get("latissimus dorsi"),
    }
    if key in manual and manual[key]:
        return manual[key], "exact"
    exact = index.get(key)
    if exact:
        return exact, "exact"

    text = normalize(name)
    part = (muscle.get("body_part") or "").lower()
    if any(word in text for word in ("face", "jaw", "tongue", "cheek", "eye", "mouth")):
        return FMA_GROUPS["face"], "regional"
    if any(word in text for word in ("neck", "cervical", "sternocleidomastoid", "scalene")):
        return FMA_GROUPS["neck"], "regional"
    if any(word in text for word in ("shoulder", "deltoid", "rotator", "supraspinatus", "infraspinatus", "teres")):
        return FMA_GROUPS["shoulder"], "regional"
    if any(word in text for word in ("pectoral", "chest", "serratus")):
        return FMA_GROUPS["pectoral"], "regional"
    if any(word in text for word in ("forearm", "wrist")):
        return FMA_GROUPS["forearm"], "regional"
    if any(word in text for word in ("hand", "finger", "thumb", "palm")):
        return FMA_GROUPS["hand"], "regional"
    if any(word in text for word in ("foot", "toe", "ankle", "plantar")):
        return FMA_GROUPS["foot"], "regional"
    if any(word in text for word in ("calf", "gastrocnemius", "soleus", "tibialis", "peroneus", "fibular", "popliteus")):
        return FMA_GROUPS["leg"], "regional"
    if any(word in text for word in ("thigh", "quadriceps", "hamstring", "femoris", "adductor", "gracilis")):
        return FMA_GROUPS["thigh"], "regional"
    if any(word in text for word in ("hip", "glute", "pelvis", "obturator", "gemellus")):
        return FMA_GROUPS["pelvis"], "regional"
    if any(word in text for word in ("abdom", "oblique", "rectus", "transverse", "core")):
        return FMA_GROUPS["abdomen"], "regional"
    if part == "arms":
        return FMA_GROUPS["upper_limb"], "regional"
    if part == "lower body":
        return FMA_GROUPS["lower_limb"], "regional"
    if part == "core":
        return FMA_GROUPS["trunk"], "regional"
    return FMA_GROUPS["trunk"], "regional"


def load_food_index():
    atlas = [json.loads(line) for line in ATLAS.read_text(encoding="utf-8").splitlines()]
    culinary = json.loads(CULINARY.read_text(encoding="utf-8"))
    exact = {}
    prepared = {}
    for item in atlas:
        for label in [item["display_name"], *item.get("aliases", [])]:
            exact.setdefault(ingredient_key(label), ("Ingredient Atlas", item))
            prepared.setdefault(
                ingredient_key(label, strip_prep=True),
                ("Ingredient Atlas", item),
            )
    for item in culinary:
        for label in [item.get("alt", {}).get("en", "")]:
            if label:
                exact.setdefault(ingredient_key(label), ("Culinary Assets", item))
    # Explicit base-ingredient aliases; these are disclosed as generic ingredient
    # illustrations in the curation note and never presented as a prepared dish.
    aliases = {
        "brazil nuts": "brazil nut", "pine nuts": "pine nut", "pumpkin seeds": "pumpkin seed",
        "red apple": "apple", "pear": "pear", "red grapes": "red grape", "green grapes": "green grape",
        "black coffee": "coffee", "low fat milk 1": "milk", "low fat milk 2": "milk",
        "low fat milk 1 percent": "milk", "low fat milk 2 percent": "milk", "buffalo milk": "milk",
        "lactose free milk": "milk", "low fat mozzarella": "mozzarella", "low fat cottage cheese": "cottage cheese",
        "light cream": "cream", "chicken burger patty": "chicken", "beef burger patty": "beef",
        "fava beans cooked": "fava bean", "brown rice cooked": "brown rice", "basmati rice cooked": "basmati rice",
        "jasmine rice cooked": "jasmine rice", "egyptian rice cooked": "rice", "rice cooked": "rice",
        "molokhia jute leaves": "jute leaves", "instant oatmeal": "oats", "wheat tortilla": "tortilla",
        "corn tortilla": "corn tortilla", "cauliflower rice": "cauliflower", "wheat germ": "wheat germ",
        "wheat bran": "wheat bran", "skim milk powder": "milk powder", "coconut water": "coconut water",
        "halloumi cheese": "halloumi", "roumy cheese": "cheese", "portobello mushrooms": "portobello mushroom",
        "nori seaweed": "nori", "hot chili pepper": "chili pepper", "sole fish": "sole",
        # Reviewed visual equivalents with a clear base-ingredient limitation.
        "duck meat": "duck", "rabbit meat": "rabbit", "greek yogurt low fat": "greek yogurt",
        "greek yogurt full fat": "greek yogurt", "greek yogurt fat free": "greek yogurt",
        "pine nuts": "pine nuts mediterranean", "corn tortilla": "tortilla", "oats dry": "oats",
        "pumpkin seeds": "pumpkin seeds pepitas", "tofu firm": "extra firm tofu", "tofu silken": "silken tofu",
        "brown rice cooked": "brown long grain rice", "soy milk unsweetened": "soy milk",
        "almond milk unsweetened": "almond milk", "baba ghanoush": "baba ganoush",
        "semolina dry": "unenriched semolina", "anchovies": "preserved anchovies",
        "grapefruit": "florida pink red grapefruit", "chicory": "chicory green",
        "blackcurrants": "black currant", "redcurrants": "red white currant",
        "black eyed peas cooked": "black eyed pea", "split peas cooked": "green mature seed split pea",
        "quinoa dry": "uncooked quinoa", "light mayonnaise": "mayonnaise",
        "dark chocolate 70": "dark chocolate", "calamari squid": "calamari",
        "sole fish": "dover sole", "lean ground beef 90": "ground beef",
        "regular ground beef 80": "ground beef",
    }
    for target, source in aliases.items():
        if ingredient_key(source) in exact:
            prepared.setdefault(ingredient_key(target), exact[ingredient_key(source)])
    return atlas, culinary, exact, prepared


def download_job(job):
    key, url, target = job
    target = pathlib.Path(target)
    if target.exists() and target.stat().st_size > 500:
        return key, True, str(target)
    target.parent.mkdir(parents=True, exist_ok=True)
    last = "download failed"
    for attempt in range(6):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "LogicFitTrainingMediaImporter/1.0"})
            with urllib.request.urlopen(req, timeout=60) as response:
                payload = response.read()
                if response.status != 200 or len(payload) < 500:
                    raise ValueError(f"invalid response {response.status}, {len(payload)} bytes")
                if key.startswith("fma|") and not payload.startswith(b"\x89PNG\r\n\x1a\n"):
                    raise ValueError("BodyParts3D did not return a PNG image")
                temp = target.with_suffix(target.suffix + ".part")
                temp.write_bytes(payload)
                temp.replace(target)
                return key, True, str(target)
        except Exception as exc:
            last = str(exc)
            time.sleep(min(2 ** attempt, 20))
    return key, False, last


def build(db_path: pathlib.Path, do_download: bool):
    muscles = [dict(zip(("id", "name_ar", "name_en", "body_part"), row)) for row in get_rows(db_path, "training_muscles", "id,name_ar,name_en,body_part")]
    foods = [dict(zip(("id", "name_ar", "name_en"), row)) for row in get_rows(db_path, "training_foods", "id,name_ar,name_en")]
    ex_db = json.loads(EXERCISES.read_text(encoding="utf-8"))
    entries = []
    gaps = []
    assets = {}
    jobs = []

    fma_map = fma_index()
    muscle_map = {}
    for muscle in muscles:
        fma_id, match = select_fma(muscle, fma_map)
        muscle_map[muscle["id"]] = (fma_id, match)
        key = f"fma|{fma_id}"
        local = OUT / "anatomy" / f"{fma_id}.png"
        assets.setdefault(key, {
            "path": str(local.resolve()),
            "name_ar": muscle["name_ar"],
            "name_en": muscle["name_en"],
            "provenance": {
                "source_name": "BodyParts3D / Anatomography",
                "source_url": "https://lifesciencedb.jp/bp3d/info_en/webapi/",
                "license_name": "CC BY 4.0",
                "license_url": "https://dbarchive.biosciencedbc.jp/en/bodyparts3d/lic.html",
                "attribution_text": "BodyParts3D © Life Science Integrated Database Center, licensed under CC BY 4.0 International.",
                "credit": "BodyParts3D / Life Science Integrated Database Center",
            },
        })
        config = {
            "Common": {"Version": "4.0", "TreeName": "partof"},
            "Part": [
                {"PartName": "FMA231424", "PartColor": "F0D2A0", "PartOpacity": 0.1},
                {"PartName": fma_id, "PartColor": "E59500", "PartOpacity": 1.0},
            ],
            "Window": {"ImageWidth": 512, "ImageHeight": 512, "BackgroundColor": "F8F8FF"},
        }
        url = "https://lifesciencedb.jp/bp3d/API/image?" + urllib.parse.quote(json.dumps(config, separators=(",", ":")))
        jobs.append((key, url, str(local)))
        entries.append({"kind": "muscles", "owner_id": muscle["id"], "links": [{"asset_key": key, "role": "map"}]})
        if match == "regional":
            gaps.append({
                "kind": "muscles", "owner_id": muscle["id"], "reason_code": "regional_anatomy_map",
                "reason_text_ar": "المعروض خريطة تشريحية للمنطقة العضلية الأقرب؛ لم يتوفر في الأطلس المفتوح شكل مستقل مطابق لهذه العضلة تحديدًا.",
                "reason_text_en": "This is a licensed anatomy map of the closest muscle region; the open atlas did not provide a separately rendered structure for this exact catalog muscle.",
                "source_query": muscle["name_en"],
            })

    mapped_exercises = set()
    for exercise in ex_db["entries"]:
        links = []
        for link in exercise["links"]:
            asset_key = link["asset_key"]
            source, relpath = asset_key.split("|", 1)
            source_folder = source.replace(" ", "_")
            local = OUT / "exercises" / source_folder / pathlib.PurePosixPath(relpath)
            source_meta = EXERCISE_LICENSES[source]
            assets[asset_key] = {
                "path": str(local.resolve()),
                "name_ar": f"{exercise['name_ar']} — {link['role']}",
                "name_en": f"{exercise['name_en']} — {link['role']}",
                "provenance": source_meta,
            }
            # Exercise downloader stores under the same stable source path.
            downloaded = TMP / "exercise-source-files" / source_folder / pathlib.PurePosixPath(relpath)
            local.parent.mkdir(parents=True, exist_ok=True)
            if downloaded.exists() and not local.exists():
                local.parent.mkdir(parents=True, exist_ok=True)
                try:
                    local.hardlink_to(downloaded)
                except OSError:
                    local.write_bytes(downloaded.read_bytes())
            url = {
                "free-exercise-db": "https://cdn.jsdelivr.net/gh/yuhonas/free-exercise-db@main/exercises/",
                "RepDB": "https://cdn.jsdelivr.net/gh/RepDB/exercise-dataset@main/",
                "MarvinNazari CC0": "https://cdn.jsdelivr.net/gh/MarvinNazari/exercise-images@main/",
            }[source] + urllib.parse.quote(relpath, safe="/._-()")
            jobs.append((asset_key, url, str(local)))
            links.append(link)
        entries.append({"kind": "exercises", "owner_id": exercise["owner_id"], "links": links})
        mapped_exercises.add(exercise["owner_id"])
        if all(link["role"] == "gallery" for link in links):
            gaps.append({
                "kind": "exercises", "owner_id": exercise["owner_id"], "reason_code": "isometric_single_pose",
                "reason_text_ar": "هذا تمرين ثبات؛ المصدر المرخّص يوفر وضعية توضيحية واحدة ولا توجد حركة بداية/نهاية متغيرة.",
                "reason_text_en": "This is an isometric hold. The licensed source provides one explanatory pose because there is no changing start/end range of motion.",
                "source_query": exercise["name_en"],
            })

    target_exercises = {
        row["name_en"]: row
        for row in (
            dict(zip(("id", "name_ar", "name_en"), value))
            for value in get_rows(db_path, "training_exercises", "id,name_ar,name_en")
        )
    }
    free_rows = json.loads(FREE_EXERCISE_CATALOG.read_text(encoding="utf-8"))
    repdb_rows = json.loads(REPDB_CATALOG.read_text(encoding="utf-8"))["exercises"]
    source_rows = {
        "free-exercise-db": {row["name"]: row for row in free_rows},
        "RepDB": {row["name_en"]: row for row in repdb_rows},
    }
    variant_explanations = {
        "reference_variant": (
            "الصورة المرجعية للنسخة بالبار؛ قد يختلف نوع الجهاز/القبضة عن صياغة الاسم العامة.",
            "The reference shows the barbell version; equipment or grip may differ from the generic catalog title.",
        ),
        "equipment_variant": (
            "الصورة تعرض نسخة باستخدام kettlebell؛ الحركة تستهدف الظنبوبية لكن الأداة تختلف عن الاسم العام.",
            "The reference uses a kettlebell; the tibialis movement is the same family, but the equipment differs from the generic title.",
        ),
        "band_variant": (
            "الصورة تعرض ضغطًا بقبضة عكسية مع حزام مقاومة؛ هذه إضافة مقاومة تختلف عن النسخة الأساسية.",
            "The reference uses a reverse-grip bench press with resistance bands; that resistance setup differs from the base variation.",
        ),
        "grip_variant": (
            "الصورة لرفعة snatch deadlift؛ عرض القبضة ليس موضحًا بدقة في الصورة.",
            "The reference is a snatch deadlift; the exact hand spacing is not verifiable from the image alone.",
        ),
        "setup_variant": (
            "الصورة تعرض straight-arm pulldown؛ إعداد تثبيت لوح الكتف قد يختلف عن السجل.",
            "The image shows a straight-arm pulldown; scapular setup emphasis may differ from this catalog entry.",
        ),
        "arm_angle_variant": (
            "الصورة تعرض دورانًا داخليًا/خارجيًا بالكابل؛ زاوية الذراع 90° ليست مؤكدة في الرسم.",
            "The image shows a cable internal/external rotation; the specific 90-degree arm angle is not confirmed in the illustration.",
        ),
        "body_position_variant": (
            "الصورة تعرض دوران الساعد بالدمبل في وضع الاستلقاء؛ وضع الجسم قد يختلف عن النسخة العامة.",
            "The illustration shows dumbbell forearm rotation while lying down; body position may differ from the generic title.",
        ),
        "angle_variant": (
            "الصورة توضح back extension؛ زاوية 45 درجة قد تختلف حسب الجهاز الظاهر.",
            "The illustration shows a back extension; the exact 45-degree bench angle may vary from the pictured setup.",
        ),
    }
    for target_name, (source, source_name, variant_code) in CURATED_EXERCISE_ALIASES.items():
        target = target_exercises.get(target_name)
        if target is None or target["id"] in mapped_exercises:
            continue
        source_row = source_rows[source].get(source_name)
        if source_row is None:
            raise RuntimeError(f"Curated source exercise not found: {source}: {source_name}")
        if source == "free-exercise-db":
            source_paths = list(source_row.get("images", []))[:2]
            links = [
                {"asset_key": f"{source}|{path}", "role": role}
                for role, path in zip(("start", "end"), source_paths)
            ]
        else:
            flat = source_row.get("images", {}).get("flat", {})
            if flat.get("start") and flat.get("peak"):
                links = [
                    {"asset_key": f"{source}|{flat['start']}", "role": "start"},
                    {"asset_key": f"{source}|{flat['peak']}", "role": "end"},
                ]
            elif flat.get("main"):
                links = [{"asset_key": f"{source}|{flat['main']}", "role": "gallery"}]
            else:
                raise RuntimeError(f"Curated source lacks free-tier images: {source}: {source_name}")
        for link in links:
            asset_key = link["asset_key"]
            _, relpath = asset_key.split("|", 1)
            source_folder = source.replace(" ", "_")
            local = OUT / "exercises" / source_folder / pathlib.PurePosixPath(relpath)
            assets[asset_key] = {
                "path": str(local.resolve()),
                "name_ar": f"{target['name_ar']} — {link['role']}",
                "name_en": f"{target_name} — {link['role']}",
                "provenance": EXERCISE_LICENSES[source],
            }
            url_base = {
                "free-exercise-db": "https://cdn.jsdelivr.net/gh/yuhonas/free-exercise-db@main/exercises/",
                "RepDB": "https://cdn.jsdelivr.net/gh/RepDB/exercise-dataset@main/",
            }[source]
            jobs.append((asset_key, url_base + urllib.parse.quote(relpath, safe="/._-()"), str(local)))
        entries.append({"kind": "exercises", "owner_id": target["id"], "links": links})
        mapped_exercises.add(target["id"])
        if variant_code:
            reason_ar, reason_en = variant_explanations[variant_code]
            gaps.append({
                "kind": "exercises", "owner_id": target["id"], "reason_code": "curated_exercise_variant",
                "reason_text_ar": reason_ar,
                "reason_text_en": reason_en,
                "source_query": f"{target_name} -> {source_name}",
            })

    # Some Free Exercise DB records duplicate the exact same bitmap in both
    # sequence slots. Use RepDB's distinct licensed start/peak pair for this
    # dynamic row exercise, and show static holds as one gallery pose with an
    # explicit bilingual explanation instead of pretending the duplicate
    # frames demonstrate range of motion.
    static_hold_source_names = {
        "Seated_Floor_Hamstring_Stretch",
        "One_Arm_Against_Wall",
        "Brachialis-SMR",
        "Standing_Hamstring_and_Calf_Stretch",
        "The_Straddle",
    }
    exercise_names = {
        row[0]: row[1]
        for row in get_rows(db_path, "training_exercises", "id,name_en")
    }
    for entry in entries:
        if entry["kind"] != "exercises":
            continue
        by_role = {link["role"]: link["asset_key"] for link in entry["links"]}
        if not {"start", "end"}.issubset(by_role):
            continue
        start_asset = assets[by_role["start"]]
        end_asset = assets[by_role["end"]]
        if not pathlib.Path(start_asset["path"]).is_file() or not pathlib.Path(end_asset["path"]).is_file():
            continue  # The source download step will resolve the files below.
        start_hash = hashlib.sha256(pathlib.Path(start_asset["path"]).read_bytes()).hexdigest()
        end_hash = hashlib.sha256(pathlib.Path(end_asset["path"]).read_bytes()).hexdigest()
        if start_hash != end_hash:
            continue

        source_relpath = by_role["start"].split("|", 1)[1]
        source_name = pathlib.PurePosixPath(source_relpath).parts[0]
        owner_id = entry["owner_id"]
        if source_name == "Reverse_Grip_Bent-Over_Rows":
            source = "RepDB"
            source_exercise = source_rows[source].get("Reverse Grip Bent Over Row")
            if source_exercise is None:
                raise RuntimeError("RepDB lacks a distinct reverse-grip row image pair.")
            flat = source_exercise.get("images", {}).get("flat", {})
            if not flat.get("start") or not flat.get("peak"):
                raise RuntimeError("RepDB reverse-grip row lacks start/peak images.")
            replacement_links = []
            for role, relpath in (("start", flat["start"]), ("end", flat["peak"])):
                key = f"{source}|{relpath}"
                local = OUT / "exercises" / source.replace(" ", "_") / pathlib.PurePosixPath(relpath)
                assets[key] = {
                    "path": str(local.resolve()),
                    "name_ar": f"{exercise_names[owner_id]} — {role}",
                    "name_en": f"Reverse Grip Bent Over Row — {role}",
                    "provenance": EXERCISE_LICENSES[source],
                }
                url = "https://cdn.jsdelivr.net/gh/RepDB/exercise-dataset@main/" + urllib.parse.quote(relpath, safe="/._-()")
                jobs.append((key, url, str(local)))
                replacement_links.append({"asset_key": key, "role": role})
            entry["links"] = replacement_links
            gaps.append({
                "kind": "exercises", "owner_id": owner_id,
                "reason_code": "distinct_licensed_rom_pair",
                "reason_text_ar": "استُخدمت صورتا البداية والذروة المرخصتان من RepDB لأن ملف المصدر الآخر كان يكرر الصورة نفسها في المرحلتين. يُعرض التمرين نفسه مع إسناد الترخيص.",
                "reason_text_en": "RepDB's distinct licensed start/peak frames replace an identical duplicated source frame, preserving a meaningful range-of-motion pair for the same exercise.",
                "source_query": "Reverse Grip Bent-Over Rows -> RepDB: Reverse Grip Bent Over Row",
            })
        elif source_name in static_hold_source_names:
            entry["links"] = [{"asset_key": by_role["start"], "role": "gallery"}]
            gaps.append({
                "kind": "exercises", "owner_id": owner_id,
                "reason_code": "static_hold_identical_source_frames",
                "reason_text_ar": "ملفا البداية والنهاية في المصدر متطابقان بكسليًا لأنها وضعية إطالة/ثبات مستمرة؛ احتُفظ بصورة واحدة واضحة بدل عرض صورتين مكررتين على أنهما مدى حركة.",
                "reason_text_en": "The source start/end files are pixel-identical for this sustained stretch/hold. One clear image is retained instead of presenting duplicate frames as a range-of-motion sequence.",
                "source_query": exercise_names[owner_id],
            })
        else:
            raise RuntimeError(f"Unexpected identical exercise sequence frames: {exercise_names[owner_id]}")

    atlas, culinary, food_index, prepared_food_index = load_food_index()
    mapped_foods = set()
    for food in foods:
        exact_key = ingredient_key(food["name_en"])
        item = food_index.get(exact_key)
        match_kind = "exact"
        if item is None:
            item = prepared_food_index.get(
                ingredient_key(food["name_en"], strip_prep=True)
            )
            match_kind = "ingredient_only"
        if item is None:
            gaps.append({
                "kind": "foods", "owner_id": food["id"], "reason_code": "no_verified_food_match",
                "reason_text_ar": "لم يُعثر على صورة مطابقة ومرخّصة للاستخدام التجاري في الأطالس المفتوحة التي تمت مراجعتها؛ تُرك العنصر بلا صورة لتجنب صورة مضللة.",
                "reason_text_en": "No commercially licensed exact image was found in the open catalogs reviewed. The item is intentionally left without an image rather than showing a misleading substitute.",
                "source_query": food["name_en"],
            })
            continue
        source, source_item = item
        if source == "Ingredient Atlas":
            relpath = source_item["file_name"]
            key = "ingredient-atlas|" + relpath
            local = OUT / "foods" / "ingredient-atlas" / pathlib.PurePosixPath(relpath)
            url = "https://huggingface.co/datasets/ionicam/ingredient-atlas/resolve/main/" + urllib.parse.quote(relpath, safe="/._-()")
            provenance = {
                "source_name": "Ingredient Atlas",
                "source_url": "https://github.com/ionmesca/ingredient-atlas",
                "license_name": "CC0-1.0",
                "license_url": "https://creativecommons.org/publicdomain/zero/1.0/",
                "attribution_text": "Ingredient Atlas images and metadata are dedicated to CC0-1.0; images are AI-generated and reviewed on a best-effort basis.",
                "credit": "Ingredient Atlas (CC0-1.0; AI-generated)",
            }
            image_name_en = source_item["display_name"]
        else:
            relpath = source_item["webp"]
            key = "culinary-assets|" + relpath
            local = OUT / "foods" / "culinary-assets" / pathlib.PurePosixPath(relpath)
            url = "https://cdn.jsdelivr.net/gh/cosmintrica/culinary-assets@main/" + urllib.parse.quote(relpath, safe="/._-()")
            provenance = {
                "source_name": "Culinary Assets",
                "source_url": "https://github.com/cosmintrica/culinary-assets",
                "license_name": "CC0-1.0",
                "license_url": "https://creativecommons.org/publicdomain/zero/1.0/",
                "attribution_text": "Culinary Assets illustrations are dedicated to CC0-1.0.",
                "credit": "Culinary Assets (CC0-1.0)",
            }
            image_name_en = source_item["alt"]["en"]
        assets[key] = {
            "path": str(local.resolve()),
            "name_ar": food["name_ar"],
            "name_en": image_name_en,
            "provenance": provenance,
        }
        jobs.append((key, url, str(local)))
        entries.append({"kind": "foods", "owner_id": food["id"], "links": [{"asset_key": key, "role": "cover"}]})
        mapped_foods.add(food["id"])
        if match_kind == "ingredient_only":
            gaps.append({
                "kind": "foods", "owner_id": food["id"], "reason_code": "generic_ingredient_image",
                "reason_text_ar": "الصورة لمكوّن/مادة أساسية مطابقة، وليست صورة موثقة لطريقة الطهي أو الوصفة المحددة لهذا السجل.",
                "reason_text_en": "The image shows the matching base ingredient, not a verified photo of this record's specific cooking method or recipe.",
                "source_query": food["name_en"],
            })

    for row in get_rows(db_path, "training_exercises", "id,name_ar,name_en"):
        if row[0] not in mapped_exercises:
            gaps.append({
                "kind": "exercises", "owner_id": row[0], "reason_code": "no_verified_exercise_match",
                "reason_text_ar": "لم توجد صورتا بداية ونهاية مطابقـتان في مصادر التمارين ذات الترخيص التجاري/CC0 التي تمت مراجعتها؛ لم نستخدم تمرينًا قريبًا قد يشرح الحركة خطأ.",
                "reason_text_en": "No matching start/end poses were found in the reviewed commercially licensed/CC0 exercise sources. A similar but different exercise was not substituted because it could teach the movement incorrectly.",
                "source_query": row[2],
            })

    # A single licensed illustration can still be useful as a reference, but
    # must not be mistaken for a complete two-frame movement guide.
    explained = {(note["kind"], note["owner_id"]) for note in gaps}
    for entry in entries:
        if entry["kind"] != "exercises" or not entry["links"]:
            continue
        if not all(link["role"] == "gallery" for link in entry["links"]):
            continue
        key = ("exercises", entry["owner_id"])
        if key in explained:
            continue
        name = exercise_names.get(entry["owner_id"], entry["owner_id"])
        gaps.append({
            "kind": "exercises", "owner_id": entry["owner_id"],
            "reason_code": "licensed_single_pose_only",
            "reason_text_ar": "المصدر المرخّص المتاح لهذا السجل يوفّر وضعية توضيحية واحدة فقط؛ تظهر كمرجع بصري ولا يُدّعى أنها تغطي وضع البداية والنهاية أو مدى الحركة كاملًا.",
            "reason_text_en": "The available licensed source provides one illustrative pose only. It is shown as a visual reference and is not presented as a complete start/end or range-of-motion guide.",
            "source_query": name,
        })
        explained.add(key)

    if do_download:
        unique = {job[0]: job for job in jobs}
        failed = []
        started = time.monotonic()
        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
            futures = [pool.submit(download_job, job) for job in unique.values()]
            for count, future in enumerate(concurrent.futures.as_completed(futures), 1):
                key, ok, detail = future.result()
                if not ok:
                    failed.append({"key": key, "error": detail})
                if count % 25 == 0 or count == len(futures):
                    print(f"assets {count}/{len(futures)}, failed {len(failed)}, {time.monotonic()-started:.0f}s", flush=True)
        if failed:
            (TMP / "source-image-download-failures.json").write_text(json.dumps(failed, ensure_ascii=False, indent=2), encoding="utf-8")
            raise RuntimeError(f"{len(failed)} source images could not be downloaded; see source-image-download-failures.json")

    used_asset_keys = {link["asset_key"] for entry in entries for link in entry["links"]}
    assets = {key: asset for key, asset in assets.items() if key in used_asset_keys}
    jobs = [job for job in jobs if job[0] in used_asset_keys]
    missing = [key for key, asset in assets.items() if not pathlib.Path(asset["path"]).is_file() or pathlib.Path(asset["path"]).stat().st_size < 500]
    if missing:
        raise RuntimeError(f"{len(missing)} media assets are missing. Run with --download first.")
    output = {"assets": assets, "entries": entries, "gaps": gaps}
    MANIFEST_OUT.write_text(json.dumps(output, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(json.dumps({
        "muscles": {"total": len(muscles), "linked": len(muscles) - sum(x["kind"] == "muscles" and x["reason_code"] != "regional_anatomy_map" for x in gaps), "regional": sum(x["kind"] == "muscles" for x in gaps)},
        "exercises": {"total": len(get_rows(db_path, "training_exercises", "id")), "linked": len(mapped_exercises), "unmatched": len(get_rows(db_path, "training_exercises", "id"))-len(mapped_exercises)},
        "foods": {"total": len(foods), "linked": len(mapped_foods), "unmatched": len(foods)-len(mapped_foods)},
        "unique_images": len(assets), "entries": len(entries), "curation_notes": len(gaps), "manifest": str(MANIFEST_OUT),
    }, ensure_ascii=False, indent=2))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", default=str(pathlib.Path.home() / "AppData/Local/Temp/top-gym-alpha/top_gym_alpha.sqlite"))
    parser.add_argument("--download", action="store_true")
    args = parser.parse_args()
    build(pathlib.Path(args.db), args.download)


if __name__ == "__main__":
    main()
