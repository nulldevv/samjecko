#import "SHVoiceDecoder.h"
#import "SHCommon.h"
#include <opus/opusfile.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>

static void SHWriteLE(unsigned char *p, uint32_t value, int bytes) { for (int i=0;i<bytes;i++) p[i]=(unsigned char)(value>>(i*8)); }
@implementation SHVoiceDecoder
+ (NSURL *)decodeOpusData:(NSData *)data cancelled:(BOOL (^)(void))cancelled error:(NSError **)error {
    const size_t maxInput=16*1024*1024;
    const ogg_int64_t maxFrames=48000LL*300; // Bounded memory, disk space and decoding time on old devices.
    int code=0;
    if (!data.length || data.length>maxInput) { if(error)*error=SHMakeError(SHErrorBadResponse,L(@"Couldn't play the voice message."));return nil; }
    OggOpusFile *opus=op_open_memory(data.bytes,data.length,&code);
    if (!opus) { if(error)*error=SHMakeError(SHErrorBadResponse,L(@"Couldn't play the voice message."));return nil; }
    NSURL *url=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"gramify-voice-%@.wav",SHUniqueIdentifier()]]];
    FILE *file=NULL;
    BOOL ok=NO;
    ogg_int64_t frames=0;
    unsigned char header[44]={0};
    opus_int16 pcm[5760*2];
    if (op_pcm_total(opus,-1)<=maxFrames && !(cancelled && cancelled())) file=fopen(url.path.fileSystemRepresentation,"wb");
    if (file) {
        chmod(url.path.fileSystemRepresentation,0600);
        ok=fwrite(header,1,sizeof(header),file)==sizeof(header);
        int holes=0;
        while (ok) {
            if (cancelled && cancelled()) {ok=NO;break;}
            int count=op_read_stereo(opus,pcm,5760*2);
            if (count==OP_HOLE && ++holes<=8) continue;
            if (count<0) {ok=NO;break;}
            if (!count) break;
            holes=0;frames+=count;
            if(frames>maxFrames || fwrite(pcm,sizeof(opus_int16)*2,count,file)!=(size_t)count) {ok=NO;break;}
        }
        if(ok && frames>0) {
            uint32_t bytes=(uint32_t)(frames*4);
            memcpy(header,"RIFF",4);SHWriteLE(header+4,bytes+36,4);memcpy(header+8,"WAVEfmt ",8);
            SHWriteLE(header+16,16,4);SHWriteLE(header+20,1,2);SHWriteLE(header+22,2,2);
            SHWriteLE(header+24,48000,4);SHWriteLE(header+28,48000*4,4);SHWriteLE(header+32,4,2);SHWriteLE(header+34,16,2);
            memcpy(header+36,"data",4);SHWriteLE(header+40,bytes,4);
            ok=fseek(file,0,SEEK_SET)==0 && fwrite(header,1,sizeof(header),file)==sizeof(header);
        } else ok=NO;
        if(fclose(file)!=0)ok=NO;
    }
    op_free(opus);
    if(!ok) {[[NSFileManager defaultManager] removeItemAtURL:url error:nil];if(error)*error=SHMakeError(SHErrorBadResponse,L(@"Couldn't play the voice message."));return nil;}
    return url;
}
@end
