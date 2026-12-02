f=$(ls -t /Library/Logs/CrashReporter/python_*.plist | head -n1)
echo $f
grep -A14 'Thread 0 Crashed' $f | head -30
grep -E 'Exception Type|Exception Codes|r0:|r4:|r8:|pc:' $f | head
