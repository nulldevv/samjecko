from __future__ import with_statement
import plistlib
import pprint

pl = plistlib.readPlist('/System/Library/SpringBoardPlugins/Assistant.uibundle/Info.plist')
pprint.pprint(pl)
