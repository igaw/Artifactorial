# Pinned by digest so Dependabot opens a PR (and CI rebuilds) whenever Debian
# republishes trixie-slim, e.g. with security fixes.
FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0

LABEL maintainer="Daniel Wagner <wagi@monom.org>"

ENV DEBIAN_FRONTEND=noninteractive

# Install Python, then the pinned dependencies from requirements.txt into a
# venv (keeps pip from fighting Debian's own python3-* packages)
RUN apt-get update -q && \
    apt-get install --no-install-recommends --yes python3 python3-venv && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*
ENV PATH=/opt/venv/bin:$PATH
COPY requirements.txt /tmp/requirements.txt
RUN python3 -m venv /opt/venv && \
    pip install --no-cache-dir -r /tmp/requirements.txt && \
    rm /tmp/requirements.txt

# Create the django project
WORKDIR /app/
# startproject writes a random SECRET_KEY into settings.py; drop it so no key
# ships in the public image (website/custom_settings.py requires one at runtime)
RUN chmod 775 /app ;\
    django-admin startproject website /app && \
    sed -i '/^SECRET_KEY = /d' /app/website/settings.py

# Add entrypoint
COPY share/entrypoint.sh /entrypoint.sh
ENTRYPOINT ["/entrypoint.sh"]

# Add sources
COPY Artifactorial/ /app/Artifactorial/
COPY share/settings.py /app/website/custom_settings.py
COPY share/urls.py /app/website/urls.py

# Setup application
RUN echo "INSTALLED_APPS.append(\"Artifactorial\")" >> /app/website/settings.py && \
    echo "from Artifactorial.settings import *" >> /app/website/settings.py && \
    echo "from website.custom_settings import *" >> /app/website/settings.py && \
    # Collect static files (needs some key to load settings; not kept)
    SECRET_KEY=collectstatic-build-only python3 manage.py collectstatic --noinput
