nextflow.enable.dsl = 2

def cfg = new groovy.json.JsonSlurper().parse(new File("${projectDir}/config/project.json"))
params.samples = "${projectDir}/config/samples.tsv"
params.outdir = "${projectDir}/results/nextflow"
params.threads = cfg.threads
params.reference = cfg.reference
params.ensembl_url = cfg.ensembl_url

process DOWNLOAD_READS {
    tag "$run"
    cpus params.threads
    publishDir "${projectDir}/input", mode: 'copy'

    input:
    tuple val(run), val(layout)

    output:
    tuple val(run), val(layout), path("raw_${run}"), emit: reads

    script:
    """
    bash "${projectDir}/scripts/stages.sh" download "${run}" "${layout}" ${task.cpus} "raw_${run}" "${projectDir}/input/raw_${run}"
    """
}

process DOWNLOAD_REFERENCE {
    publishDir "${projectDir}/references", mode: 'copy'

    input:
    val url
    val accession

    output:
    path 'wuhan_hu1', emit: ref

    script:
    """
    bash "${projectDir}/scripts/reference.sh" wuhan_hu1 "${url}" "${accession}"
    """
}

process FASTQC_RAW {
    tag "$run"
    cpus 2
    publishDir "${params.outdir}/qc_raw", mode: 'copy'

    input:
    tuple val(run), val(layout), path(raw)

    output:
    tuple val(run), path("qcraw_${run}"), emit: qc

    script:
    """
    bash "${projectDir}/scripts/stages.sh" qc "${raw}" "qcraw_${run}" ${task.cpus}
    """
}

process TRIM {
    tag "$run"
    cpus params.threads
    publishDir "${params.outdir}/trimmed", mode: 'copy'

    input:
    tuple val(run), val(layout), path(raw), path(qc)

    output:
    tuple val(run), val(layout), path("trim_${run}"), emit: reads

    script:
    """
    bash "${projectDir}/scripts/stages.sh" trim "${run}" "${layout}" "${raw}" "trim_${run}" ${task.cpus}
    """
}

process FASTQC_TRIMMED {
    tag "$run"
    cpus 2
    publishDir "${params.outdir}/qc_trimmed", mode: 'copy'

    input:
    tuple val(run), val(layout), path(trim)

    output:
    tuple val(run), path("qctrim_${run}"), emit: qc

    script:
    """
    bash "${projectDir}/scripts/stages.sh" qc "${trim}" "qctrim_${run}" ${task.cpus}
    """
}

process INDEX_REFERENCE {
    publishDir "${params.outdir}/reference", mode: 'copy'
    input:
    path ref

    output:
    path 'index', emit: index

    script:
    """
    bash "${projectDir}/scripts/stages.sh" index "${ref}" index "${params.reference}"
    """
}

process ALIGNMENT {
    tag "$run"
    cpus params.threads
    publishDir "${params.outdir}/alignment", mode: 'copy'

    input:
    tuple val(run), val(layout), path(trim), path(qc)
    path idx

    output:
    tuple val(run), path("align_${run}"), emit: bam

    script:
    """
    bash "${projectDir}/scripts/stages.sh" map "${run}" "${layout}" "${trim}" "${idx}" "align_${run}" ${task.cpus} "${params.reference}"
    """
}

process COVERAGE {
    tag "$run"
    publishDir "${params.outdir}/coverage", mode: 'copy'

    input:
    tuple val(run), path(aln)

    output:
    tuple val(run), path("coverage_${run}"), emit: metrics

    script:
    """
    bash "${projectDir}/scripts/stages.sh" coverage "${run}" "${aln}" "coverage_${run}"
    """
}

process VARIANTS {
    tag "$run"
    publishDir "${params.outdir}/variants", mode: 'copy'

    input:
    tuple val(run), path(aln)
    path idx

    output:
    tuple val(run), path("variants_${run}"), emit: vcf

    script:
    """
    bash "${projectDir}/scripts/stages.sh" variants "${run}" "${aln}" "${idx}" "variants_${run}" "${params.reference}"
    """
}

process MULTIQC {
    publishDir "${params.outdir}/multiqc", mode: 'copy'

    input:
    path analysis_dirs

    output:
    path 'multiqc_report.html', emit: report
    path 'multiqc_data', emit: data

    script:
    """
    bash "${projectDir}/scripts/stages.sh" multiqc . ${analysis_dirs.join(' ')}
    """
}

workflow {
    log.info "BioSample: ${cfg.biosample}"
    log.info "Referencja: ${params.reference}"
    log.info "Metadane: ${params.samples}"
    log.info "Wyniki: ${params.outdir}"

    runs_ch = Channel.fromPath(params.samples, checkIfExists: true)
        .splitCsv(header: true, sep: '\t')
        .map { row -> tuple(row.run, row.layout) }
        .ifEmpty { error "Brak runow w samples.tsv" }

    DOWNLOAD_READS(runs_ch)
    DOWNLOAD_REFERENCE(Channel.value(params.ensembl_url), Channel.value(params.reference))
    INDEX_REFERENCE(DOWNLOAD_REFERENCE.out.ref)

    FASTQC_RAW(DOWNLOAD_READS.out.reads)
    TRIM(DOWNLOAD_READS.out.reads.join(FASTQC_RAW.out.qc))
    FASTQC_TRIMMED(TRIM.out.reads)
    ALIGNMENT(TRIM.out.reads.join(FASTQC_TRIMMED.out.qc), INDEX_REFERENCE.out.index)
    COVERAGE(ALIGNMENT.out.bam)
    VARIANTS(ALIGNMENT.out.bam, INDEX_REFERENCE.out.index)

    reports_ch = FASTQC_RAW.out.qc.map { id, dir -> dir }
        .mix(TRIM.out.reads.map { id, layout, dir -> dir })
        .mix(FASTQC_TRIMMED.out.qc.map { id, dir -> dir })
        .mix(COVERAGE.out.metrics.map { id, dir -> dir })
        .mix(VARIANTS.out.vcf.map { id, dir -> dir })
        .collect()
    MULTIQC(reports_ch)
}
