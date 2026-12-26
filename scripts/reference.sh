#!/usr/bin/env bash
# Download Ensembl FASTA and verify identity against NCBI RefSeq.
set -euo pipefail
out="$1"; url="$2"; accession="$3"
mkdir -p "$out"
curl --fail --location --retry 5 --retry-all-errors --connect-timeout 30 \
  "$url" -o "$out/ensembl.fa.gz"
gzip -dc "$out/ensembl.fa.gz" > "$out/ensembl.fa"
curl --fail --location --retry 5 --retry-all-errors --connect-timeout 30 \
  "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi?db=nuccore&id=$accession&rettype=fasta&retmode=text" \
  -o "$out/$accession.fa"
python - "$out/ensembl.fa" "$out/$accession.fa" "$accession" <<'PY'
import hashlib, sys
from pathlib import Path

def read_fasta(p):
    lines = Path(p).read_text().splitlines()
    if not lines or not lines[0].startswith(">") or sum(x.startswith(">") for x in lines)!=1:
        raise SystemExit("Oczekiwano jednego rekordu FASTA: "+p)
    return lines[0][1:].split()[0], "".join(lines[1:]).upper()

_, ens = read_fasta(sys.argv[1])
name, ref = read_fasta(sys.argv[2])
if name != sys.argv[3] or len(ref) != 29903 or ens != ref:
    raise SystemExit("Ensembl i NCBI nie daja identycznej sekwencji NC_045512.2; nie kontynuuje.")
print("Referencje identyczne; dlugosc:", len(ref))
print("SHA256:", hashlib.sha256(ref.encode()).hexdigest())
PY
sha256sum "$out/"*.fa > "$out/reference_sha256.txt"
