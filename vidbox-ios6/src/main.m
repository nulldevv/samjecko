#import <UIKit/UIKit.h>
#import "VBApp.h"
#import "CVFoundationCompatibility.h"
int main(int argc,char **argv) { @autoreleasepool { CVInstallFoundationCompatibility(); return UIApplicationMain(argc,argv,nil,NSStringFromClass([VBApp class])); } }
