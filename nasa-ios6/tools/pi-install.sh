#!/bin/bash
# Installs the proxy on the Pi WITHOUT Docker: a venv + systemd unit. (Building a container image on the Pi's USB
# stick rebooted it twice; a venv with two wheels is the light way.) Run by tools/deploy-proxy.ps1 through `bash -s`.
set -e
D=/home/your-user/nasa
mkdir -p "$D/cache"
cd "$D"
echo "throttled: $(vcgencmd get_throttled 2>/dev/null)"
if [ ! -x "$D/venv/bin/python" ]; then
  nice -n 19 python3 -m venv --system-site-packages "$D/venv"
fi
# Pillow is the only missing piece (requests is a system package); nice + ionice keep the stick responsive
nice -n 19 ionice -c3 "$D/venv/bin/pip" install -q --no-cache-dir Pillow requests 2>&1 | tail -n 3 || true
"$D/venv/bin/python" -c "import PIL, requests; print('PIL', PIL.__version__, 'requests', requests.__version__)"
sudo tee /etc/systemd/system/nasa-proxy.service >/dev/null <<EOF
[Unit]
Description=nasa.example.com backend for the NASA iOS app (iOS 6)
After=network-online.target
Wants=network-online.target

[Service]
User=your-user
WorkingDirectory=$D
Environment=NASA_HOST=nasa.example.com NASA_PORT=8731 NASA_CACHE=$D/cache NASA_YT_HELPER=""
ExecStart=$D/venv/bin/python -u $D/nasa_proxy.py
Restart=always
RestartSec=5
Nice=5

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable nasa-proxy.service >/dev/null 2>&1
sudo systemctl restart nasa-proxy.service
sleep 3
systemctl is-active nasa-proxy.service
curl -s -m 10 http://127.0.0.1:8731/health; echo
