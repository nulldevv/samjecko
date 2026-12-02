extern "C" id UIGetScreenImage();
var img = [UIImage imageWithCGImage:UIGetScreenImage()];
[UIImagePNGRepresentation(img) writeToFile:@"/tmp/screen.png" atomically:YES];
