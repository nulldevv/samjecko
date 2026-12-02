import ctypes

for path in ['/tmp/AssistantUI.fixed']:
    try:
        lib = ctypes.cdll.LoadLibrary(path)
        print("SUCCESS:", path, lib)
    except Exception, e:
        print("FAILED:", path, "->", str(e))
