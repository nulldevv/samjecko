#!/usr/bin/env python3
"""iMic PC Receiver

Receives real-time PCM audio streamed over UDP from the iOS iMic app
and plays it through your PC/Mac speakers or virtual microphone.

Usage:
    python3 receiver.py [--port 12345] [--rate 16000] [--tcp]
"""
import argparse
import socket
import sys

def main():
    parser = argparse.ArgumentParser(description="iMic PC Receiver")
    parser.add_argument("--port", type=int, default=12345, help="Port to listen on (default: 12345)")
    parser.add_argument("--rate", type=int, default=16000, help="Sample rate in Hz (default: 16000)")
    parser.add_argument("--tcp", action="store_true", help="Listen on TCP instead of UDP")
    args = parser.parse_args()

    # Try importing PyAudio or sounddevice for direct audio output
    audio_stream = None
    try:
        import pyaudio
        p = pyaudio.PyAudio()
        audio_stream = p.open(format=pyaudio.paInt16,
                              channels=1,
                              rate=args.rate,
                              output=True,
                              frames_per_buffer=1024)
        print("[*] Using PyAudio for direct playback.")
    except ImportError:
        try:
            import sounddevice as sd
            import numpy as np
            print("[*] Using sounddevice for direct playback.")
            # We will use raw stream
            audio_stream = sd.RawOutputStream(samplerate=args.rate, channels=1, dtype='int16')
            audio_stream.start()
        except ImportError:
            print("[!] Neither PyAudio nor sounddevice found.")
            print("[!] Piping raw PCM (s16le, mono, %d Hz) to stdout." % args.rate)
            print("[!] Tip: You can pipe to ffplay: python3 receiver.py | ffplay -f s16le -ar %d -ac 1 -" % args.rate)

    if args.tcp:
        sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        sock.bind(("0.0.0.0", args.port))
        sock.listen(1)
        print(f"[*] iMic TCP Receiver listening on 0.0.0.0:{args.port} (rate: {args.rate} Hz)...")
        conn, addr = sock.accept()
        print(f"[+] Connected to iMic from {addr}")
        try:
            while True:
                data = conn.recv(4096)
                if not data:
                    break
                if audio_stream:
                    audio_stream.write(data)
                else:
                    sys.stdout.buffer.write(data)
                    sys.stdout.buffer.flush()
        except KeyboardInterrupt:
            print("\n[*] Stopped.")
        finally:
            conn.close()
            sock.close()
    else:
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sock.bind(("0.0.0.0", args.port))
        print(f"[*] iMic UDP Receiver listening on 0.0.0.0:{args.port} (rate: {args.rate} Hz)...")
        try:
            while True:
                data, addr = sock.recvfrom(65536)
                if audio_stream:
                    audio_stream.write(data)
                else:
                    sys.stdout.buffer.write(data)
                    sys.stdout.buffer.flush()
        except KeyboardInterrupt:
            print("\n[*] Stopped.")
        finally:
            sock.close()

if __name__ == "__main__":
    main()
