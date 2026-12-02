rm -rf /var/mobile/Library/Logs/CrashReporter/*.plist /Library/Logs/CrashReporter/python_* /Library/Logs/CrashReporter/backupd_*
rm -f /var/mobile/Library/Preferences/com.saurik.mobilesubstrate.dat /tmp/siri_bootstrap.log
killall SpringBoard
sleep 50
ls -t /var/mobile/Library/Logs/CrashReporter /Library/Logs/CrashReporter | head -n 6
cat /tmp/siri_bootstrap.log | grep -v -E 'constructor|Hooked'
