grep 'ReportCrash' /var/log/syslog | grep -E 'Process: |Exception|Thread 0 Crashed|Thread 1 Crashed|Thread [0-9]+ Crashed' | tail -n 4 | cut -c1-200
n=$(grep -n 'Formulating crash report for process SpringBoard' /var/log/syslog | tail -n1 | cut -d: -f1)
sed -n "$n,+90p" /var/log/syslog | grep -E 'Exception|Crashed|^.{0,60}ReportCrash.*  [0-9]+ +[A-Za-z]' | cut -c40-170 | head -45
