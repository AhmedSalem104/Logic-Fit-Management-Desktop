import concurrent.futures
import json
import pathlib
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]
TMP = ROOT / "tmp" / "training-media-import"
MANIFEST = TMP / "exercise-import-manifest.json"
OUT = TMP / "exercise-source-files"


def source_url(source, path):
    path = path.replace("\\", "/")
    if source == "free-exercise-db":
        base = "https://cdn.jsdelivr.net/gh/yuhonas/free-exercise-db@main/exercises/"
    elif source == "RepDB":
        base = "https://cdn.jsdelivr.net/gh/RepDB/exercise-dataset@main/"
    elif source == "MarvinNazari CC0":
        base = "https://cdn.jsdelivr.net/gh/MarvinNazari/exercise-images@main/"
    else:
        raise ValueError(f"Unknown source: {source}")
    return base + urllib.parse.quote(path, safe="/._-()")


def download(item):
    source, path = item
    target = OUT / source.replace(" ", "_") / pathlib.PurePosixPath(path)
    if target.is_file() and target.stat().st_size > 500:
        return True, str(target)
    target.parent.mkdir(parents=True, exist_ok=True)
    url = source_url(source, path)
    for attempt in range(6):
        try:
            req = urllib.request.Request(
                url,
                headers={"User-Agent": "LogicFitTrainingMediaImporter/1.0"},
            )
            with urllib.request.urlopen(req, timeout=45) as response:
                data = response.read()
            if len(data) < 500:
                raise ValueError(f"Unexpectedly small image ({len(data)} bytes)")
            temp = target.with_suffix(target.suffix + ".part")
            temp.write_bytes(data)
            temp.replace(target)
            return True, str(target)
        except urllib.error.HTTPError as exc:
            if exc.code == 404:
                return False, f"{source}|{path}: 404"
            time.sleep(min(2 ** attempt, 20))
        except Exception as exc:
            time.sleep(min(2 ** attempt, 20))
            last = str(exc)
    return False, f"{source}|{path}: {last}"


def main():
    raw = json.loads(MANIFEST.read_text(encoding="utf-8"))
    items = set()
    for entry in raw["entries"]:
        for link in entry["links"]:
            source, path = link["asset_key"].split("|", 1)
            items.add((source, path))
    successes = 0
    failures = []
    started = time.monotonic()
    with concurrent.futures.ThreadPoolExecutor(max_workers=14) as pool:
        futures = [pool.submit(download, item) for item in sorted(items)]
        for count, future in enumerate(concurrent.futures.as_completed(futures), 1):
            ok, value = future.result()
            if ok:
                successes += 1
            else:
                failures.append(value)
            if count % 100 == 0 or count == len(futures):
                print(
                    f"{count}/{len(futures)} completed; {successes} images; "
                    f"{len(failures)} unresolved; {time.monotonic()-started:.0f}s",
                    flush=True,
                )
    (TMP / "exercise-download-failures.json").write_text(
        json.dumps(failures, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print(json.dumps({"assets": len(items), "downloaded": successes, "missing": len(failures)}))
    if failures:
        sys.exit(2)


if __name__ == "__main__":
    main()
