FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl bzip2 gzip graphviz git && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL https://github.com/conda-forge/miniforge/releases/latest/download/Miniforge3-Linux-x86_64.sh -o /tmp/miniforge.sh && bash /tmp/miniforge.sh -b -p /opt/conda && rm /tmp/miniforge.sh
ENV PATH=/opt/conda/bin:$PATH
COPY envs/ /tmp/envs/
RUN conda config --system --set channel_priority strict && \
    conda env create -p /opt/engines -f /tmp/envs/engines.yaml && \
    conda env create -p /opt/tools -f /tmp/envs/tools.yaml && conda clean -afy
ENV PATH=/opt/engines/bin:/opt/tools/bin:/opt/conda/bin:$PATH
WORKDIR /work
CMD ["bash"]
