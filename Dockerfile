# Base fijada por digest (la de "latest" del 2026-11-23) para que el entorno sea reproducible.
FROM quay.io/jupyter/datascience-notebook@sha256:7f230d6a36baccb24fa811971f159a20e77a21bcae1ad689cbb467892147ebe1

COPY requirements.txt /tmp/requirements.txt
RUN pip install --no-cache-dir -r /tmp/requirements.txt
