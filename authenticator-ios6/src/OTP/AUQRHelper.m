#import "AUQRHelper.h"
#import "qrcodegen.h"

@implementation AUQRHelper

+ (UIImage *)imageForString:(NSString *)string {
    return [self imageForString:string targetSize:280.0f];
}

+ (UIImage *)imageForString:(NSString *)string targetSize:(CGFloat)targetSize {
    if (!string || string.length == 0) return nil;
    
    const char *text = [string UTF8String];
    uint8_t qrcode[qrcodegen_BUFFER_LEN_MAX];
    uint8_t tempBuffer[qrcodegen_BUFFER_LEN_MAX];
    
    bool success = qrcodegen_encodeText(text, tempBuffer, qrcode,
                                        qrcodegen_Ecc_LOW,
                                        qrcodegen_VERSION_MIN,
                                        qrcodegen_VERSION_MAX,
                                        qrcodegen_Mask_AUTO,
                                        true);
    if (!success) {
        return nil;
    }
    
    int qrSize = qrcodegen_getSize(qrcode);
    int border = 4;
    int totalModules = qrSize + border * 2;
    
    int scale = (int)(targetSize / totalModules);
    if (scale < 1) scale = 1;
    
    int imageSize = totalModules * scale;
    
    // Allocate RGB bitmap buffer
    size_t bytesPerRow = (size_t)imageSize * 4;
    uint8_t *bitmapData = (uint8_t *)calloc(imageSize * imageSize, 4);
    if (!bitmapData) return nil;
    
    // Fill white background
    memset(bitmapData, 255, (size_t)imageSize * imageSize * 4);
    
    // Draw black modules
    for (int y = 0; y < qrSize; y++) {
        for (int x = 0; x < qrSize; x++) {
            if (qrcodegen_getModule(qrcode, x, y)) {
                int startX = (x + border) * scale;
                int startY = (y + border) * scale;
                for (int py = 0; py < scale; py++) {
                    for (int px = 0; px < scale; px++) {
                        size_t offset = ((size_t)(startY + py) * imageSize + (startX + px)) * 4;
                        bitmapData[offset + 0] = 0;   // R
                        bitmapData[offset + 1] = 0;   // G
                        bitmapData[offset + 2] = 0;   // B
                        bitmapData[offset + 3] = 255; // A
                    }
                }
            }
        }
    }
    
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(bitmapData, imageSize, imageSize, 8, bytesPerRow, colorSpace, kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(colorSpace);
    
    if (!ctx) {
        free(bitmapData);
        return nil;
    }
    
    CGImageRef cgImage = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    free(bitmapData);
    
    if (!cgImage) return nil;
    
    UIImage *resultImage = [UIImage imageWithCGImage:cgImage scale:1.0f orientation:UIImageOrientationUp];
    CGImageRelease(cgImage);
    
    return resultImage;
}

@end
