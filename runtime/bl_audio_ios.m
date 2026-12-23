#import <AVFoundation/AVFoundation.h>
#include "bl_ios.h"
void bl_ios_audio_session_start(void) {
    NSError *error=nil;
    AVAudioSession *session=AVAudioSession.sharedInstance;
    if(![session setCategory:AVAudioSessionCategoryPlayback error:&error] ||
       ![session setActive:YES error:&error]) NSLog(@"Audio session: %@",error);
}
