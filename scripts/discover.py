"""Resolve BioSample -> NCBI SRA runs; do not guess accessions."""
import csv
import io
import json
from pathlib import Path
import re
import time
import urllib.parse
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
cfg = json.loads((ROOT / "config/project.json").read_text())
biosample = cfg["biosample"]
base = "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/"


def request(endpoint, **params):
    url = base + endpoint + "?" + urllib.parse.urlencode(params)
    for i in range(5):
        try:
            with urllib.request.urlopen(url, timeout=60) as response:
                return response.read().decode("utf-8-sig")
        except OSError:
            if i == 4:
                raise
            time.sleep(2 ** i)


def main():
    hits = json.loads(request("esearch.fcgi", db="sra", term=f"{biosample}[All Fields]", retmax=100, retmode="json"))["esearchresult"]
    ids = hits["idlist"]
    if not ids or int(hits["count"]) > len(ids):
        raise SystemExit("Brak runow lub niepelna lista SRA. Sprawdz BioSample.")
    raw = request("efetch.fcgi", db="sra", id=",".join(ids), rettype="runinfo", retmode="text")
    (ROOT / "config/runinfo.csv").write_text(raw)
    runs = []
    for row in csv.DictReader(io.StringIO(raw)):
        if row.get("BioSample") != biosample:
            continue
        run = row.get("Run", "")
        layout = row.get("LibraryLayout", "").upper()
        platform = row.get("Platform", "").upper()
        if not re.fullmatch(r"[SED]RR[0-9]+", run):
            raise SystemExit(f"Niepoprawny identyfikator: {run}")
        if layout not in ("SINGLE", "PAIRED") or platform != "ILLUMINA":
            raise SystemExit(f"Nieobslugiwany typ danych {run}: {layout}, {platform}. Potok wymaga odczytow Illumina.")
        runs.append((run, layout, platform))
    if not runs:
        raise SystemExit("NCBI nie zwrocilo runow nalezacych do tego BioSample.")
    runs = sorted(set(runs))
    if len({r[0] for r in runs}) != len(runs):
        raise SystemExit("Niejednoznaczne metadane runow.")
    with (ROOT / "config/samples.tsv").open("w", newline="") as out:
        wr = csv.writer(out, delimiter="\t", lineterminator="\n")
        wr.writerow(("run", "layout", "platform"))
        wr.writerows(runs)
    for row in runs:
        print(*row, sep="\t")


if __name__ == "__main__":
    main()
