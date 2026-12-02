# The v15 backend stand-in for the NASA iOS app 3.12 on iOS 6 (see nasa_proxy.py).
FROM python:3.12-slim

# (no apt step on purpose: the Pi's USB stick is slow and a heavy build once tripped its watchdog)
RUN pip install --no-cache-dir requests Pillow

COPY nasa_proxy.py /app/nasa_proxy.py
COPY assets /app/assets
WORKDIR /app
VOLUME /cache

ENV NASA_HOST=localhost NASA_PORT=8731 NASA_CACHE=/cache
EXPOSE 8731
CMD ["python", "-u", "/app/nasa_proxy.py"]
