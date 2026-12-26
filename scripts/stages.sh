#!/usr/bin/env bash
# Wspolne polecenia obliczeniowe dla Snakemake i Nextflow.
set -euo pipefail
stage="$1"; shift

case "$stage" in
download)
    run="$1"; layout="$2"; threads="$3"; out="$4"; cache="${5:-}"
    mkdir -p "$out"
    if [[ -n "$cache" && -f "$cache/.complete" && "$cache" != "$out" ]]; then
        cp -a "$cache/." "$out/"
    else
        scratch="$(mktemp -d)"
        trap 'rm -rf "$scratch"' EXIT
        sra_cache="${SRA_CACHE:-/opt/project-cache/sra}"
        mkdir -p "$scratch/fastq" "$scratch/tmp" "$sra_cache"
        # SRA Toolkit: dane z NCBI.
        prefetch --max-size 50G --output-directory "$sra_cache" "$run"
        fasterq-dump "$sra_cache/$run/$run.sra" --threads "$threads" --split-files \
          -O "$scratch/fastq" -t "$scratch/tmp"
        if [[ "$layout" == "PAIRED" ]]; then
            for mate in 1 2; do
                pigz -p "$threads" -c "$scratch/fastq/${run}_${mate}.fastq" > "$out/${run}_${mate}.fastq.gz"
            done
        else
            f="$scratch/fastq/$run.fastq"
            [[ -f "$f" ]] || f="$scratch/fastq/${run}_1.fastq"
            pigz -p "$threads" -c "$f" > "$out/${run}_1.fastq.gz"
        fi
    fi
    gzip -t "$out/${run}_1.fastq.gz"
    if [[ "$layout" == "PAIRED" ]]; then gzip -t "$out/${run}_2.fastq.gz"; fi
    touch "$out/.complete"
    ;;
qc)
    raw="$1"; out="$2"; threads="$3"
    mkdir -p "$out"
    fastqc -t "$threads" -o "$out" "$raw/"*.fastq.gz
    ;;
trim)
    run="$1"; layout="$2"; raw="$3"; out="$4"; threads="$5"
    mkdir -p "$out"
    args=(--in1 "$raw/${run}_1.fastq.gz" --out1 "$out/${run}_trimmed_1.fastq.gz")
    if [[ "$layout" == "PAIRED" ]]; then
      args+=(--in2 "$raw/${run}_2.fastq.gz" --out2 "$out/${run}_trimmed_2.fastq.gz" --detect_adapter_for_pe)
    fi
    fastp "${args[@]}" --thread "$threads" --html "$out/${run}_fastp.html" --json "$out/${run}_fastp.json"
    ;;
index)
    ref="$1"; out="$2"; acc="$3"
    mkdir -p "$out"
    cp "$ref/$acc.fa" "$out/$acc.fa"
    bwa index "$out/$acc.fa"
    samtools faidx "$out/$acc.fa"
    ;;
map)
    run="$1"; layout="$2"; trim="$3"; index="$4"; out="$5"; threads="$6"; acc="$7"
    mkdir -p "$out"
    reads=("$trim/${run}_trimmed_1.fastq.gz")
    if [[ "$layout" == "PAIRED" ]]; then reads+=("$trim/${run}_trimmed_2.fastq.gz"); fi
    bwa mem -t "$threads" -R "@RG\tID:$run\tSM:$run\tPL:ILLUMINA" "$index/$acc.fa" "${reads[@]}" | \
      samtools sort -o "$out/$run.bam" -
    samtools index "$out/$run.bam"
    samtools quickcheck "$out/$run.bam"
    ;;
coverage)
    run="$1"; aln="$2"; out="$3"
    mkdir -p "$out"
    samtools flagstat "$aln/$run.bam" > "$out/${run}.flagstat.txt"
    samtools depth -aa "$aln/$run.bam" > "$out/${run}.depth.tsv"
    samtools coverage "$aln/$run.bam" > "$out/${run}.coverage.tsv"
    ;;
variants)
    run="$1"; aln="$2"; index="$3"; out="$4"; acc="$5"
    mkdir -p "$out"
    bcftools mpileup -f "$index/$acc.fa" -a FORMAT/DP -Ou "$aln/$run.bam" | \
      bcftools call --ploidy 1 -mv -Ou | \
      bcftools norm -f "$index/$acc.fa" -Oz -o "$out/$run.vcf.gz"
    bcftools index -t "$out/$run.vcf.gz"
    bcftools stats "$out/$run.vcf.gz" > "$out/$run.bcftools.stats.txt"
    ;;
multiqc)
    out="$1"; shift
    mkdir -p "$out"
    multiqc "$@" -o "$out" --force
    ;;
*) echo "Unknown stage: $stage" >&2; exit 2 ;;
esac
