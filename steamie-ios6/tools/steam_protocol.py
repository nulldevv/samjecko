"""Extract the small set of Valve protobuf layouts used by our own CM codec.

Input: SteamDatabase/Protobufs/steam (Valve's published wire layouts).
No credentials, generated implementation, or external protobuf runtime is used.
The resulting resource is checked in so builds need no schema download.
"""
import json
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
messages = {}


def parse(text, parent=""):
    outer = list(text)
    for m in re.finditer(r"\bmessage\s+(\w+)\s*\{", text):
        # Nested definitions are handled by their nearest parent only.
        if outer[m.start()] == " ":
            continue
        depth, end = 1, m.end()
        while depth and end < len(text):
            depth += (text[end] == "{") - (text[end] == "}")
            end += 1
        name = parent + m[1]
        body = text[m.end():end - 1]
        flat = parse(body, name + ".")
        fields = []
        for f in re.finditer(r"\b(optional|repeated|required)\s+([.\w]+)\s+(\w+)\s*=\s*(\d+)", flat):
            fields.append([int(f[4]), f[3], f[2].lstrip("."), f[1] == "repeated"])
        messages[name] = fields
        outer[m.start():end] = " " * (end - m.start())
    return "".join(outer)


for path in root.glob("*.proto"):
    text = re.sub(r"//[^\n]*|/\*.*?\*/", "", path.read_text(), flags=re.S)
    parse(text)

needed = {"CMsgProtoBufHeader", "CMsgMulti", "CMsgClientHello", "CMsgClientLogon",
          "CMsgClientLogonResponse", "CMsgClientHeartBeat"}
for method in ("GetMyChatRoomGroups", "GetChatRoomGroupState", "GetMessageHistory", "SendChatMessage"):
    for suffix in ("Request", "Response"):
        needed.add("CChatRoom_" + method + "_" + suffix)
result = {}
while needed:
    name = needed.pop()
    if name in result:
        continue
    fields = messages[name]
    normalized = []
    for num, field, kind, repeated in fields:
        if kind in messages:
            needed.add(kind)
        elif kind.startswith("E") or ".E" in kind:
            kind = "int32"
        normalized.append([num, field, kind, repeated])
    result[name] = normalized
output = pathlib.Path(__file__).resolve().parents[1] / "Resources" / "SteamProtocol.json"
output.write_text(json.dumps(result, separators=(",", ":")), encoding="utf-8")
print(f"Wrote {len(result)} message layouts ({output.stat().st_size} bytes)")
