# Preserved working-copy variants

Both original working directories were retained. The cleaned snapshots are
published separately as whatsapp-ios6 and whatsapp-ios6-git. The latter has
additional DTLS start/input/tick diagnostics and timeout handling in core/wa_rtc.c,
extra STUN logging and heartbeat declarations in WASession, and extra imports.
The main directory omits those additions. These differences are not evidence
that either version passes runtime tests; migration did not combine them.

Monocypher license formatting and localized InfoPlist values also differed.
The extracted localization trees are excluded from both exports. The git copy
also retains its standalone FixPlist.cs source tool, without its compiled EXE.
