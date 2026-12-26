#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mode="${1:-both}"
mkdir -p reports/snakemake reports/nextflow /opt/project-cache/work
if [[ ! -s config/samples.tsv ]]; then
    python scripts/discover.py
fi
if [[ "$mode" == "both" || "$mode" == "snakemake" ]]; then
    snakemake --cores 4 --dry-run
    snakemake --cores 4 --dag --forceall | dot -Tsvg > reports/snakemake/dag.svg
    snakemake --cores 4 --printshellcmds --rerun-incomplete
    snakemake --cores 4 --report reports/snakemake/report.html
    cp results/snakemake/multiqc/multiqc_report.html reports/snakemake/multiqc_report.html
fi
if [[ "$mode" == "both" || "$mode" == "nextflow" ]]; then
    stamp="$(date +%Y%m%d_%H%M%S)"
    dir="reports/nextflow/$stamp"
    mkdir -p "$dir"
    nextflow run main.nf -w /opt/project-cache/work \
        -with-report "$dir/report.html" -with-timeline "$dir/timeline.html" \
        -with-trace "$dir/trace.txt" -with-dag "$dir/dag.html"
    cp results/nextflow/multiqc/multiqc_report.html "$dir/multiqc_report.html"
fi
if [[ "$mode" != "both" && "$mode" != "snakemake" && "$mode" != "nextflow" ]]; then
    echo "Uzyj: bash run.sh [both|snakemake|nextflow]" >&2
    exit 2
fi
