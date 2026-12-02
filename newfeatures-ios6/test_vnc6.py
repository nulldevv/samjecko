from vncdotool.client import VNCDoToolClient
print([m for m in dir(VNCDoToolClient) if not m.startswith('_')])