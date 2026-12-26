# Projekt zaliczeniowy: analiza wariantów SARS-CoV-2

## Cel i zakres
Identyfikacja wariantów w istniejących danych sekwencjonowania BioSample SAMN33344176 względem genomu Wuhan-Hu-1 NC_045512.2. Dwie implementacje WMS: Snakemake i Nextflow (DSL2). Obie uruchamiają identyczne polecenia z katalogu scripts; umożliwia to porównanie przepływu pracy bez zmiany metody analizy. Każdy run jest analizowany osobno; agregowane są raporty jakości, nie odczyty różnych runów. Wyniki służą analizie obserwacyjnej i edukacyjnej, nie interpretacji klinicznej ani wnioskowaniu o właściwościach wirusa.

## 1. Dane wejściowe
- BioSample: [SAMN33344176](https://www.ebi.ac.uk/ena/browser/view/SAMN33344176). Skrypt discover.py odczytuje prawdziwe runy z NCBI E-utilities i zapisuje pełny RunInfo oraz prosty manifest. Nie zakłada z góry liczby runów ani typu biblioteki. Obsługiwane są krótkie odczyty Illumina SE i PE. Jeżeli metadane wskazują inną technologię, skrypt kończy działanie z informacją zamiast stosować nieodpowiednie narzędzia.
- [NC_045512.2](https://www.ncbi.nlm.nih.gov/nuccore/NC_045512.2), Wuhan-Hu-1. [Ensembl COVID-19](https://covid-19.ensembl.org/Sars_cov_2/Info/Annotation) używa assembly ASM985889v3 / MN908947.3. Skrypt SH pobiera FASTA z Ensembl oraz RefSeq z NCBI, porównuje sekwencje (nie tylko długość), a do analizy wykorzystuje oryginalną nazwę NC_045512.2. Niezgodność zatrzymuje potok.
- SRA Toolkit: prefetch i fasterq-dump, z kompresją pigz. Duże pliki pozostają poza GitHubem.

## 2. Struktura projektu

- Snakefile: reguły Snakemake.
- main.nf i nextflow.config: procesy oraz workflow Nextflow.
- config/project.json: identyfikator BioSample, referencja, URL Ensembl, domyślna liczba wątków.
- config/samples.tsv i config/runinfo.csv: generowane przez discover.py; manifest zawiera run, layout, platformę. Można je dodać do repozytorium po pobraniu.
- scripts/discover.py: odkrycie runów na podstawie BioSample.
- scripts/reference.sh: pobranie i kontrola zgodności referencji.
- scripts/stages.sh: wspólne etapy obliczeniowe.
- envs/engines.yaml, envs/tools.yaml: deklaracje wersji oprogramowania.
- Dockerfile: Ubuntu 22.04 i środowiska Conda; kontener zawiera oba WMS oraz narzędzia.
- run.sh: uruchomienie analizy i generowanie raportów.
- input/: surowe FASTQ; references/: pobrane referencje; results/: wyniki rozdzielone według WMS.
- reports/: raporty, które należy oddać.
- docs/design.svg: projektowy DAG, nie graf wygenerowany z rzeczywistego uruchomienia.

## 3. Instalacja i wykonanie (Windows/PyCharm/Docker)

Uruchom Docker Desktop; rozpakuj projekt do katalogu F:\to code\SARSCoV2_WMS, otwórz go w PyCharm. W PowerShell:

~~~powershell
cd "F:\to code\SARSCoV2_WMS"
docker build -t sarscov2-wms:1 .
docker run --rm -it --mount "type=bind,source=$($PWD.Path),target=/work" -v sarscov2-wms-cache:/opt/project-cache sarscov2-wms:1 bash
~~~

W kontenerze:

~~~bash
nextflow -version
snakemake --version
python scripts/discover.py
cat config/samples.tsv
bash run.sh both
~~~

Jeżeli chcesz wykonać tylko obowiązkowy system, użyj bash run.sh snakemake. Tylko Nextflow: bash run.sh nextflow. Nie dodawaj -with-conda: obie aplikacje i wszystkie narzędzia są już w tym obrazie. Potok Nextflow używa osobnego katalogu roboczego w trwałym wolumenie. SRA Toolkit zachowuje cache prefetch w wolumenie /opt/project-cache/sra. Nextflow może skorzystać z przygotowanych już plików wejściowych Snakemake, ale wykonuje wszystkie następne etapy osobno. Przy ponownym uruchomieniu Snakemake może zachować aktualne wyniki; używaj rzeczywistych raportów wykonania i nie przypisuj czasów obliczeń do odczytu z cache.

## 4. Etapy
| Etap | Program | Wynik |
|---|---|---|
| Pobranie | SRA Toolkit, curl | FASTQ.gz, FASTA |
| QC przed | FastQC | HTML i ZIP |
| Filtrowanie | fastp | FASTQ.gz, JSON/HTML |
| QC po | FastQC | HTML i ZIP |
| Indeks | BWA, SAMtools | indeks BWA i FAI |
| Mapowanie | BWA MEM, SAMtools | posortowany BAM, BAI |
| Pokrycie | SAMtools | flagstat, coverage, depth |
| Warianty | BCFtools | VCF.gz, TBI, statystyki |
| Raport | MultiQC | zbiorczy HTML |

BCFtools generuje warianty względem zweryfikowanego genomu referencyjnego, przy modelu haploidalnym. Jest to edukacyjna analiza obserwowanych odczytów, nie walidacja kliniczna. Nie dokonujemy typowania funkcjonalnego ani oceny wpływu zmian na cechy wirusa. Brak wariantu w VCF nie oznacza potwierdzenia allelu referencyjnego przy niewystarczającym pokryciu; należy sprawdzić raporty głębokości i jakości. fastp usuwa adaptery i filtruje jakość, nie usuwa specyficznych starterów PCR bez właściwego protokołu biblioteki. Jeśli dane pochodzą z metody amplicon, wyniki wymagają uwzględnienia tego ograniczenia. Nie deklarujemy kompletnej reprodukowalności: przypięto główne wersje programów, ale nie wszystkie zależności Conda i instalator Miniforge.

## 5. Raporty i oddanie
Po wykonaniu Snakemake:
- reports/snakemake/report.html – raport wykonania WMS;
- reports/snakemake/dag.svg – graf instancji zadań wygenerowany poleceniem snakemake --dag;
- reports/snakemake/multiqc_report.html – zbiorcza kontrola jakości.

Po wykonaniu Nextflow:
- reports/nextflow/<data_godzina>/report.html, timeline.html, trace.txt, dag.html, multiqc_report.html.

Wygenerowane pliki HTML i DAG należy umieścić w repozytorium. Nie przesyłaj plików FASTQ.gz, BAM ani archiwów SRA. Raporty mogą zawierać ścieżki lokalne – przed publikacją sprawdź ich zawartość.

## 6. Publikacja na GitHub
Załóż nowe repozytorium (np. SARSCoV2_WMS) w GitHub. W PowerShell, po wykonaniu obliczeń, w katalogu projektu:

~~~powershell
git init
git add .
git status
git commit -m "SARS-CoV-2 variant analysis with Snakemake and Nextflow"
git branch -M main
git remote add origin https://github.com/TWOJ_LOGIN/SARSCoV2_WMS.git
git push -u origin main
~~~

Zastąp TWOJ_LOGIN własnym loginem. Sprawdź git status i git ls-files przed wysłaniem. GitHub może wymagać logowania przez Git Credential Manager. Repozytorium prywatne umożliwia nadanie dostępu prowadzącej bez publicznego udostępniania.

## 7. Stan weryfikacji
Na etapie tworzenia projektu sprawdzono statycznie skrypty i wygenerowano graf projektowy. Nie wykonano budowy obrazu, rzeczywistego pobrania danych ani obu WMS na BioSample. Nie podano fikcyjnych wyników ani raportu wykonania. Niezbędne jest uruchomienie w Dockerze na komputerze użytkownika; w razie różnic w pakietach, metadanych lub dostępności zewnętrznych usług trzeba zweryfikować komunikaty błędów. 
