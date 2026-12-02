#!/bin/bash
for i in {1..5}; do
    timeout 3 bash -c "exec 3<>/dev/tcp/device.example.invalid/22 && cat <&3" 2>&1
    echo "--- attempt $i done ---"
done