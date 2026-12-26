# Projekt zaliczeniowy: analiza wariantów genetycznych SARS-CoV-2

## Cel i zakres projektu

Celem projektu jest identyfikacja wariantów w istniejących danych sekwencjonowania BioSample SAMN33344176 względem genomu referencyjnego Wuhan-Hu-1 (NC_045512.2). Analiza została zaimplementowana w dwóch systemach zarządzania przepływem pracy (WMS): Snakemake oraz Nextflow (DSL2).

Obie implementacje korzystają z tych samych skryptów i narzędzi bioinformatycznych. Dzięki temu można porównać sposób organizacji zadań w obu systemach bez zmiany metody analizy. Każdy run sekwencjonowania jest analizowany osobno, a raporty jakości są łączone w MultiQC. Projekt ma charakter edukacyjny i obserwacyjny.

## 1. Dane wejściowe

- **Dane sekwencjonowania:** [SAMN33344176](https://www.ebi.ac.uk/ena/browser/view/SAMN33344176). Skrypt `scripts/discover.py` pobiera metadane z NCBI E-utilities i zapisuje manifest runów oraz pełne dane RunInfo. W wykonanej analizie wykryto 10 runów Illumina typu paired-end (PE): SRR23609077–SRR23609086. Są one związane z jednym BioSample i nie są traktowane jako 10 niezależnych próbek biologicznych. Kod obsługuje również odczyty single-end (SE).
- **Genom referencyjny:** [NC_045512.2](https://www.ncbi.nlm.nih.gov/nuccore/NC_045512.2), Wuhan-Hu-1, o długości 29 903 nt. Dane [Ensembl COVID-19](https://covid-19.ensembl.org/info/data/ftp/index.html) pochodzą z assembly ASM985889v3 / MN908947.3. Skrypt `scripts/reference.sh` pobiera FASTA z Ensembl oraz RefSeq z NCBI i porównuje pełne sekwencje. W przypadku niezgodności przerywa analizę.
- **Źródło FASTA Ensembl:** [oficjalny katalog EMBL-EBI](https://ftp.ebi.ac.uk/ensemblgenomes/pub/viruses/fasta/sars_cov_2/dna/). Adres serwera został zaktualizowany w trakcie testów, ponieważ poprzedni host powodował błąd weryfikacji certyfikatu SSL.
- **Pobieranie odczytów:** SRA Toolkit (`prefetch`, `fasterq-dump`), kompresja za pomocą `pigz`. Surowe dane nie są przechowywane w repozytorium GitHub.

## 2. Struktura projektu

```text
SARSCoV2_WMS/
├── Snakefile
├── main.nf
├── nextflow.config
├── Dockerfile
├── run.sh
├── README.md
├── .gitignore
├── config/
│   ├── project.json
│   ├── samples.tsv
│   └── runinfo.csv
├── envs/
│   ├── engines.yaml
│   └── tools.yaml
├── scripts/
│   ├── discover.py
│   ├── reference.sh
│   └── stages.sh
├── input/
├── references/
├── results/
│   ├── snakemake/
│   └── nextflow/
├── reports/
│   ├── snakemake/
│   └── nextflow/
└── docs/
    └── design.svg
```

| Plik lub katalog | Przeznaczenie |
|---|---|
| `Snakefile` | Reguły, zależności oraz cele potoku Snakemake. |
| `main.nf` | Procesy, kanały i workflow Nextflow. |
| `nextflow.config` | Konfiguracja wykonania Nextflow. |
| `config/project.json` | BioSample, identyfikator referencji, URL Ensembl i domyślna liczba wątków. |
| `config/samples.tsv` | Manifest generowany przez skrypt discover.py: run, layout i platforma. |
| `config/runinfo.csv` | Szczegółowe metadane pobrane z NCBI. |
| `envs/engines.yaml` | Wersje systemów WMS i środowiska Python. |
| `envs/tools.yaml` | Wersje narzędzi bioinformatycznych. |
| `scripts/discover.py` | Identyfikacja runów dla wskazanego BioSample. |
| `scripts/reference.sh` | Pobranie i kontrola zgodności genomów referencyjnych. |
| `scripts/stages.sh` | Wspólne polecenia analityczne wykorzystywane przez oba WMS. |
| `Dockerfile` | Budowa środowiska Ubuntu 22.04 z Condą, WMS i narzędziami. |
| `run.sh` | Uruchamianie wybranego potoku i generowanie raportów. |
| `input/` | Katalog danych wejściowych; pliki FASTQ są generowane lokalnie. |
| `references/` | Pobierane genomy referencyjne. |
| `results/` | Wyniki analiz, osobno dla każdego WMS. |
| `reports/` | Raporty rzeczywistego wykonania i grafy DAG przeznaczone do oddania. |
| `docs/design.svg` | Schemat projektowy, niezależny od grafów rzeczywistych uruchomień. |

Katalogi z danymi i wynikami są uzupełniane podczas wykonania. Mogą być nieobecne lub puste bezpośrednio po pobraniu repozytorium.

## 3. Środowisko i instalacja

Projekt został uruchomiony na Windows z Docker Desktop, w kontenerze opartym na Ubuntu 22.04. Nie jest wymagana osobna instalacja Ubuntu. PyCharm może służyć do edycji kodu i obsługi terminala.

Wymagana jest działająca wirtualizacja sprzętowa, uruchomiony Docker Desktop oraz połączenie z Internetem umożliwiające pobranie obrazu bazowego, pakietów Conda, metadanych i danych wejściowych.

Wersje głównych narzędzi zadeklarowane w konfiguracji projektu:

| Narzędzie | Wersja |
|---|---|
| Python | 3.12 |
| Snakemake | 8.20.7 |
| Nextflow | 25.04.2 |
| SRA Toolkit | 3.4.1 |
| FastQC | 0.12.1 |
| fastp | 0.23.4 |
| BWA | 0.7.17 |
| SAMtools | 1.21 |
| BCFtools | 1.21 |
| MultiQC | 1.27 |
| pigz | 2.8 |

W trakcie testów SRA Toolkit w wersji 3.1.1 powodował powtarzające się błędy połączenia HTTPS. Po aktualizacji do 3.4.1 pobieranie odczytów zakończyło się poprawnie. W pliku `envs/tools.yaml` należy zachować poprawioną wersję.

### 3.1. Budowa obrazu

Uruchomić Docker Desktop i otworzyć katalog projektu w PyCharmie. W terminalu PowerShell przejść do katalogu projektu. Poniżej przykładowa lokalizacja:

```powershell
cd "F:\to code\SARSCoV2_WMS"
docker build -t sarscov2-wms:2 .
```

### 3.2. Uruchomienie kontenera

```powershell
docker run --rm -it --mount "type=bind,source=$($PWD.Path),target=/work" -v sarscov2-wms-cache:/opt/project-cache sarscov2-wms:2 bash
```

Katalog projektu jest udostępniony w kontenerze jako `/work`. Dzięki temu raporty i wyniki pozostają dostępne również po zamknięciu kontenera. Wolumen `sarscov2-wms-cache` pozwala zachować cache SRA i katalog roboczy Nextflow.

### 3.3. Sprawdzenie środowiska i przygotowanie manifestu

Polecenia wykonywane wewnątrz kontenera:

```bash
snakemake --version
nextflow -version
prefetch --version
python scripts/discover.py
cat config/samples.tsv
```

### 3.4. Wykonanie analizy

Uruchomienie obu implementacji:

```bash
bash run.sh both
```

Można również uruchomić tylko jeden system:

```bash
bash run.sh snakemake
```

lub

```bash
bash run.sh nextflow
```

Nie należy dodawać opcji `-with-conda`, ponieważ wszystkie potrzebne narzędzia znajdują się już w obrazie Docker.

Snakemake sprawdza aktualność wyników i wykonuje brakujące zadania. Nextflow korzysta z osobnego katalogu roboczego i może wykorzystać przygotowane już pliki wejściowe. Wyniki etapów analitycznych obu WMS zapisywane są oddzielnie. W związku z możliwością wykorzystania cache czasy wykonania nie stanowią kontrolowanego testu porównawczego wydajności obu WMS.

## 4. Etapy analizy

| Etap | Narzędzie | Dane wyjściowe |
|---|---|---|
| Pobranie odczytów i referencji | SRA Toolkit, curl | FASTQ.gz, FASTA |
| Kontrola jakości surowych odczytów | FastQC | HTML, ZIP |
| Przycinanie i filtrowanie | fastp | FASTQ.gz, raport JSON i HTML |
| Kontrola jakości odczytów po filtrowaniu | FastQC | HTML, ZIP |
| Indeksowanie genomu | BWA, SAMtools | Indeks BWA, FAI |
| Mapowanie, sortowanie i indeksowanie | BWA MEM, SAMtools | Posortowany BAM, BAI |
| Ocena pokrycia | SAMtools | Raporty flagstat, coverage i depth |
| Detekcja wariantów | BCFtools | VCF.gz, indeks i statystyki |
| Raport zbiorczy | MultiQC | HTML |

Przepływ danych i zależności pomiędzy procesami są zdefiniowane w Snakefile oraz main.nf. Oba systemy wywołują wspólne skrypty obliczeniowe, co ogranicza ryzyko rozbieżności w implementacji.

## 5. Wyniki i raporty z przykładowego wykonania

Test potoku przeprowadzono 26 grudnia 2026 r. dla wszystkich 10 runów związanych z BioSample SAMN33344176. Skrypt `run.sh both` uruchomił kolejno Snakemake i Nextflow. Nextflow zakończył wszystkie 73 zadania poprawnie:

| Proces Nextflow | Ukończone zadania |
|---|---:|
| DOWNLOAD_READS | 10/10 |
| DOWNLOAD_REFERENCE | 1/1 |
| INDEX_REFERENCE | 1/1 |
| FASTQC_RAW | 10/10 |
| TRIM | 10/10 |
| FASTQC_TRIMMED | 10/10 |
| ALIGNMENT | 10/10 |
| COVERAGE | 10/10 |
| VARIANTS | 10/10 |
| MULTIQC | 1/1 |
| **Łącznie** | **73/73** |

Plan początkowy Snakemake zawierał 74 zadania, w tym regułę docelową `all`. Po wykonaniu obu implementacji stwierdzono obecność wszystkich ośmiu wymaganych plików raportów i grafów oraz sprawdzono, że żaden z nich nie jest pusty.

### Snakemake

- [Raport wykonania](reports/snakemake/report.html)
- [Graf DAG](reports/snakemake/dag.svg)
- [Raport MultiQC](reports/snakemake/multiqc_report.html)

### Nextflow

- [Raport wykonania](reports/nextflow/20261226_150849/report.html)
- [Raport czasowy](reports/nextflow/20261226_150849/timeline.html)
- [Plik trace](reports/nextflow/20261226_150849/trace.txt)
- [Graf DAG](reports/nextflow/20261226_150849/dag.html)
- [Raport MultiQC](reports/nextflow/20261226_150849/multiqc_report.html)

Raporty HTML można otworzyć lokalnie w przeglądarce po pobraniu projektu z GitHuba. Grafy pokazują zależności między zadaniami; trace i raport czasowy dokumentują przebieg wykonania Nextflow.

## 6. Reprodukowalność i ograniczenia

W projekcie zastosowano konteneryzację, deklaracje wersji oprogramowania, zapis metadanych próbek, odrębne katalogi wynikowe, logi oraz raporty wykonania. Skrypt pobierający referencję sprawdza zgodność sekwencji Ensembl i NCBI oraz zapisuje sumy kontrolne SHA-256.

BCFtools generuje warianty względem zweryfikowanego genomu referencyjnego przy modelu haploidalnym. Brak wariantu w VCF nie potwierdza obecności allelu referencyjnego w obszarach o niewystarczającym pokryciu. Jeżeli biblioteka została przygotowana metodą amplicon, filtrowanie fastp nie zastępuje usuwania starterów PCR zgodnego z protokołem biblioteki.

Wyniki mają charakter edukacyjny. Projekt nie obejmuje oceny funkcjonalnego wpływu zmian, właściwości biologicznych wirusa ani interpretacji klinicznej. Zakończenie wszystkich zadań potwierdza poprawne wykonanie potoku, lecz nie stanowi niezależnej walidacji wyników biologicznych.

Wersje głównych narzędzi zostały określone w plikach YAML, ale nie przypięto wszystkich zależności pośrednich Conda ani wersji instalatora Miniforge. Z tego względu nie należy deklarować pełnej identyczności środowiska przy każdej przyszłej budowie obrazu.

## 7. Zawartość repozytorium

Repozytorium zawiera kod obu implementacji WMS, konfigurację, skrypty pomocnicze, dokumentację, manifest wejściowy oraz raporty i grafy DAG z przykładowego wykonania.

Surowe pliki FASTQ.gz, archiwa SRA, pliki BAM, pobrane referencje oraz katalogi robocze WMS nie są przesyłane do GitHuba. Są odtwarzane lokalnie przy uruchomieniu projektu. Pusty katalog input należy zachować za pomocą pliku .gitkeep.

