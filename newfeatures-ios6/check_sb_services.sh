#!/bin/bash
strings /path/to/theos/sdks/iPhoneOS6.1.sdk/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices | grep -i "touch\|event\|synthetic" | head -40