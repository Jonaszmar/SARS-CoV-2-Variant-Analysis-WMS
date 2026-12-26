import csv
configfile: "config/project.json"

with open("config/samples.tsv") as handle:
    samples = {row["run"]: row["layout"] for row in csv.DictReader(handle, delimiter="\t")}
if not samples:
    raise ValueError("Uruchom python scripts/discover.py")
RUNS = sorted(samples)
T = int(config["threads"])
ACC = config["reference"]
URL = config["ensembl_url"]
BASE = "results/snakemake"
wildcard_constraints:
    run="[SED]RR[0-9]+"

rule all:
    input:
        expand(BASE + "/coverage/coverage_{run}", run=RUNS),
        expand(BASE + "/variants/variants_{run}", run=RUNS),
        BASE + "/multiqc/multiqc_report.html"

rule download_reads:
    output:
        directory("input/raw_{run}")
    params:
        layout=lambda w: samples[w.run]
    threads: T
    log:
        BASE + "/logs/download/{run}.log"
    shell:
        "bash scripts/stages.sh download {wildcards.run:q} {params.layout:q} {threads} {output:q} > {log:q} 2>&1"

rule download_reference:
    output:
        directory("references/wuhan_hu1")
    params:
        url=URL,
        accession=ACC
    log:
        BASE + "/logs/reference.log"
    shell:
        "bash scripts/reference.sh {output:q} {params.url:q} {params.accession:q} > {log:q} 2>&1"

rule fastqc_raw:
    input:
        "input/raw_{run}"
    output:
        directory(BASE + "/qc_raw/qcraw_{run}")
    threads: 2
    log:
        BASE + "/logs/qc_raw/{run}.log"
    shell:
        "bash scripts/stages.sh qc {input:q} {output:q} {threads} > {log:q} 2>&1"

rule trim:
    input:
        raw="input/raw_{run}",
        qc=BASE + "/qc_raw/qcraw_{run}"
    output:
        directory(BASE + "/trimmed/trim_{run}")
    params:
        layout=lambda w: samples[w.run]
    threads: T
    log:
        BASE + "/logs/trim/{run}.log"
    shell:
        "bash scripts/stages.sh trim {wildcards.run:q} {params.layout:q} {input.raw:q} {output:q} {threads} > {log:q} 2>&1"

rule fastqc_trimmed:
    input:
        BASE + "/trimmed/trim_{run}"
    output:
        directory(BASE + "/qc_trimmed/qctrim_{run}")
    threads: 2
    log:
        BASE + "/logs/qc_trimmed/{run}.log"
    shell:
        "bash scripts/stages.sh qc {input:q} {output:q} {threads} > {log:q} 2>&1"

rule index_reference:
    input:
        "references/wuhan_hu1"
    output:
        directory(BASE + "/reference/index")
    params:
        accession=ACC
    log:
        BASE + "/logs/index.log"
    shell:
        "bash scripts/stages.sh index {input:q} {output:q} {params.accession:q} > {log:q} 2>&1"

rule alignment:
    input:
        trim=BASE + "/trimmed/trim_{run}",
        qc=BASE + "/qc_trimmed/qctrim_{run}",
        index=BASE + "/reference/index"
    output:
        directory(BASE + "/alignment/align_{run}")
    params:
        layout=lambda w: samples[w.run],
        accession=ACC
    threads: T
    log:
        BASE + "/logs/alignment/{run}.log"
    shell:
        "bash scripts/stages.sh map {wildcards.run:q} {params.layout:q} {input.trim:q} {input.index:q} {output:q} {threads} {params.accession:q} > {log:q} 2>&1"

rule coverage:
    input:
        BASE + "/alignment/align_{run}"
    output:
        directory(BASE + "/coverage/coverage_{run}")
    log:
        BASE + "/logs/coverage/{run}.log"
    shell:
        "bash scripts/stages.sh coverage {wildcards.run:q} {input:q} {output:q} > {log:q} 2>&1"

rule variants:
    input:
        aln=BASE + "/alignment/align_{run}",
        index=BASE + "/reference/index"
    output:
        directory(BASE + "/variants/variants_{run}")
    params:
        accession=ACC
    log:
        BASE + "/logs/variants/{run}.log"
    shell:
        "bash scripts/stages.sh variants {wildcards.run:q} {input.aln:q} {input.index:q} {output:q} {params.accession:q} > {log:q} 2>&1"

rule multiqc:
    input:
        raw=expand(BASE + "/qc_raw/qcraw_{run}", run=RUNS),
        trim=expand(BASE + "/trimmed/trim_{run}", run=RUNS),
        qc=expand(BASE + "/qc_trimmed/qctrim_{run}", run=RUNS),
        coverage=expand(BASE + "/coverage/coverage_{run}", run=RUNS),
        variants=expand(BASE + "/variants/variants_{run}", run=RUNS)
    output:
        report=BASE + "/multiqc/multiqc_report.html",
        data=directory(BASE + "/multiqc/multiqc_data")
    params:
        outdir=BASE + "/multiqc"
    log:
        BASE + "/logs/multiqc.log"
    shell:
        "bash scripts/stages.sh multiqc {params.outdir:q} {input:q} > {log:q} 2>&1"
