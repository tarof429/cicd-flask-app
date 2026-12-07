FROM python:trixie


RUN groupadd -g 1000 dbc \
    && useradd -d /app -u 1000 -g dbc -s /bin/bash dbc

WORKDIR /app

COPY requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt

COPY . .

RUN mkdir -p /app/ \
    && pip install -e . \
    && chown -R dbc:dbc /app

USER dbc

ENTRYPOINT ["dbc"]

#CMD ["tail", "-f", "/dev/null"]
