FROM python:3.12-slim-bookworm
RUN pip install --no-cache-dir minio==7.2.20
COPY configure-access.py /opt/configure-access.py
USER 65534:65534
ENTRYPOINT ["python", "/opt/configure-access.py"]
