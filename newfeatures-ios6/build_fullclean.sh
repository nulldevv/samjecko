#!/bin/bash
export THEOS=/path/to/theos
export THEOS_MAKE_PATH=$THEOS/makefiles
cd /path/to/newfeatures-ios6
make clean
rm -rf .theos
make package