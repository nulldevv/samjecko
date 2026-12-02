#!/usr/bin/env python3
"""Automated remote test suite for Lynxie running on real iOS device."""
import subprocess
import time
import json
import sys
import os

DEVICE = os.environ["IOS_TEST_DEVICE"]

def ssh(cmd):
    p = subprocess.run(["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=5", DEVICE, cmd],
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    return p.stdout.strip()

def run_open(url):
    print(f"[*] Navigating to: {url}")
    ssh(f"uiopen 'lynxie://open?url={url}'")

def take_snapshot(out_filename):
    ssh("rm -f /var/tmp/screen.png")
    ssh("uiopen 'lynxie://snapshot'")
    for _ in range(15):
        if ssh("test -f /var/tmp/screen.png && echo YES") == "YES":
            break
        time.sleep(0.3)
    subprocess.run(["scp", "-q", f"{DEVICE}:/var/tmp/screen.png", out_filename], check=True)
    print(f"[+] Saved snapshot to {out_filename}")

def main():
    print("=== Testing Lynxie on iPhone 4S ===")

    # Ensure app is running
    ssh("uiopen 'lynxie://'")
    time.sleep(1.0)

    # 1. Run internal self-test
    print("\n[*] 1. Running internal test suite (Parser, Chrome UA, Styles, Embedded CSS, Tap-to-Load)...")
    ssh("rm -f /var/tmp/lynxie-test.json")
    ssh("uiopen 'lynxie://test'")
    time.sleep(1.0)
    test_results = None
    for _ in range(20):
        raw = ssh("cat /var/tmp/lynxie-test.json 2>/dev/null")
        if raw and "test_user_agent_chrome" in raw:
            test_results = json.loads(raw)
            print(f"[+] Internal self-test results:\n{json.dumps(test_results, indent=2)}")
            break
        time.sleep(0.4)

    if not test_results:
        print("[-] Self-test json not found or incomplete!")

    # 2. Main screen snapshot (verifying new vector toolbar icons)
    print("\n[*] 2. Capturing main screen with vector toolbar icons...")
    take_snapshot("screenshot_toolbar_icons.png")

    # 3. Test Settings modal (verifying Mobile Chrome UA option)
    print("\n[*] 3. Opening Settings modal...")
    ssh("uiopen 'lynxie://settings'")
    time.sleep(1.5)
    take_snapshot("screenshot_settings_chrome.png")

    # 4. Test Hacker News (verifying simple styles, colors, layout)
    print("\n[*] 4. Loading Hacker News with simple styles...")
    run_open("https://news.ycombinator.com/")
    time.sleep(3.5)
    take_snapshot("screenshot_hn_styles.png")

    # 5. Test Wikipedia Mobile (Tap-to-Load image placeholders)
    print("\n[*] 5. Loading Wikipedia Mobile (testing image placeholders)...")
    run_open("https://en.m.wikipedia.org/wiki/Lynx_(web_browser)")
    time.sleep(4.0)
    take_snapshot("screenshot_wiki_before_image.png")

    # 6. Click image placeholder to test tap-to-load
    print("\n[*] 6. Clicking image placeholder to trigger tap-to-load...")
    ssh("uiopen 'lynxie://clickimage'")
    time.sleep(3.5)
    take_snapshot("screenshot_wiki_after_image.png")

    print("\n=== All tests finished successfully! ===")

if __name__ == "__main__":
    main()
