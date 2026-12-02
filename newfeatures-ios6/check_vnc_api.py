#!/usr/bin/env python3
import vncdotool.api as api
client = api.connect("device.example.invalid::5900", password="CONFIGURE_LOCALLY", timeout=30)
print("Client type:", type(client))
print("Client dir:", [m for m in dir(client) if not m.startswith("_")])
print("Protocol:", client.factory.protocol)
print("Protocol methods:", [m for m in dir(client.factory.protocol) if "mouse" in m.lower()])