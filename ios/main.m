#import <UIKit/UIKit.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#include <pthread.h>
#include <stdlib.h>
#include "bl_ios.h"
#include "bl_path_case.h"
#include "bl_platform_keys.h"

int bl_boot_main(int argc,char **argv);
static void *game_worker(void *arg) {
    @autoreleasepool {
        NSDictionary *session=(__bridge_transfer NSDictionary*)arg;
        NSString *root=session[@"root"];
        void (^completion)(int)=session[@"completion"];
        char *argv[]={"Bloodlines",(char*)root.fileSystemRepresentation,NULL};
        int rc=bl_boot_main(2,argv);
        dispatch_async(dispatch_get_main_queue(),^{completion(rc);});
    }
    return NULL;
}
@interface BLControls : UIView @end

@interface BLGameView : UIView
@end
@implementation BLGameView {
    UITouch *_tracked;
    CGPoint _last;
    BOOL _click;
}
+ (Class)layerClass { return CAMetalLayer.class; }
- (void)sendPosition:(CGPoint)p {
    uint32_t w,h; bl_ios_guest_size(&w,&h);
    if(self.bounds.size.width<=0 || self.bounds.size.height<=0) return;
    CGFloat x=MIN(MAX(p.x/self.bounds.size.width,0),0.999);
    CGFloat y=MIN(MAX(p.y/self.bounds.size.height,0),0.999);
    bl_ios_enqueue_position((uint32_t)(x*w),(uint32_t)(y*h));
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    if(_tracked) return;
    _tracked=touches.anyObject; _last=[_tracked locationInView:self];
    _click=!bl_ios_captured();
    if(_click){[self sendPosition:_last];bl_ios_enqueue_button(0,1);}
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    if(!_tracked||![touches containsObject:_tracked])return;
    CGPoint p=[_tracked locationInView:self];
    if(_click)[self sendPosition:p];
    else bl_ios_enqueue_motion((int)((p.x-_last.x)*2),(int)((p.y-_last.y)*2));
    _last=p;
}
- (void)finish:(NSSet<UITouch *> *)touches {
    if(_tracked&&[touches containsObject:_tracked]){
        if(_click) bl_ios_enqueue_button(0,0);
        _tracked=nil;_click=NO;
    }
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { (void)event;[self finish:touches]; }
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { (void)event;[self finish:touches]; }
@end

@interface BLController : UIViewController
@end
@implementation BLController {
    BLGameView *_game;
    UILabel *_status;
    UIButton *_start;
    UIView *_controls;
    CADisplayLink *_layoutTimer;
    BOOL _started;
}
- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)prefersHomeIndicatorAutoHidden { return YES; }
- (void)viewDidLoad {
    [super viewDidLoad]; self.view.backgroundColor=UIColor.blackColor;
    _status=[UILabel new]; _status.textColor=UIColor.whiteColor; _status.numberOfLines=0; _status.textAlignment=NSTextAlignmentCenter;
    _status.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:_status];
    _start=[UIButton buttonWithType:UIButtonTypeSystem];
    NSString *docs=NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES).firstObject;
    [[NSFileManager defaultManager] createDirectoryAtPath:[docs stringByAppendingPathComponent:@"Game"] withIntermediateDirectories:YES attributes:nil error:nil];
    _status.text=@"Local runtime build\nCopy your own supported game directory to Files → On My iPad → Bloodlines → Game, then press Start. The app expects the Vampire/ directory inside Game.";
    [_start setTitle:@"Start" forState:UIControlStateNormal];
    [_start addTarget:self action:@selector(start) forControlEvents:UIControlEventTouchUpInside];
    _start.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:_start];
    [NSLayoutConstraint activateConstraints:@[
        [_status.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_status.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:-30],
        [_status.widthAnchor constraintLessThanOrEqualToAnchor:self.view.widthAnchor multiplier:.85],
        [_start.topAnchor constraintEqualToAnchor:_status.bottomAnchor constant:20],
        [_start.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor]
    ]];
}
- (void)down:(UIButton*)b { if(b.tag>=1000)bl_ios_enqueue_button((int)b.tag-1000,1);else bl_ios_enqueue_key((uint16_t)b.tag,1); }
- (void)up:(UIButton*)b { if(b.tag>=1000)bl_ios_enqueue_button((int)b.tag-1000,0);else bl_ios_enqueue_key((uint16_t)b.tag,0); }
- (UIButton*)control:(NSString*)title tag:(NSInteger)tag {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.tag=tag;[b setTitle:title forState:UIControlStateNormal];
    b.backgroundColor=[UIColor colorWithWhite:0 alpha:.55];b.layer.cornerRadius=9;b.tintColor=UIColor.whiteColor;
    [b addTarget:self action:@selector(down:) forControlEvents:UIControlEventTouchDown];
    [b addTarget:self action:@selector(up:) forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchUpOutside|UIControlEventTouchCancel];
    return b;
}
- (void)relayout {
    if(!_game)return;
    uint32_t w,h;bl_ios_guest_size(&w,&h);
    CGRect bounds=self.view.bounds;
    CGFloat k=MIN(bounds.size.width/MAX(w,1),bounds.size.height/MAX(h,1));
    CGRect gameRect=CGRectMake((bounds.size.width-w*k)/2,(bounds.size.height-h*k)/2,w*k,h*k);
    if(!CGRectEqualToRect(_game.frame,gameRect)) _game.frame=gameRect;
    _controls.frame=bounds;
    NSArray *positions=@[@[@0,@1],@[@1,@0],@[@1,@1],@[@2,@1],@[@0,@0],@[@1,@0],@[@2,@0],@[@0,@1],@[@1,@1],@[@2,@1],@[@0,@2],@[@1,@2],@[@2,@2]];
    CGFloat size=48, gap=6, pad=22;
    NSUInteger i=0;
    for(UIView *b in _controls.subviews){
        NSArray *p=positions[i];BOOL left=i<4;
        CGFloat x=left?pad:bounds.size.width-pad-3*(size+gap);
        CGFloat y=bounds.size.height-pad-(left?2:3)*(size+gap);
        b.frame=CGRectMake(x+[p[0] doubleValue]*(size+gap),y+[p[1] doubleValue]*(size+gap),size,size);i++;
    }
}
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews];[self relayout]; }
- (void)start {
    if(_started)return;
    NSString *docs=NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES).firstObject;
    NSString *root=[docs stringByAppendingPathComponent:@"Game"];
    char vampire[4096];
    int n=snprintf(vampire,sizeof vampire,"%s/Vampire",root.fileSystemRepresentation);
    struct stat st;
    if(n<0||(size_t)n>=sizeof vampire||
       !bl_resolve_path_case(vampire,strlen(root.fileSystemRepresentation))||
       stat(vampire,&st)||!S_ISDIR(st.st_mode)){
        _status.text=@"Game/Vampire not found. Copy game data into the Game folder in Files, then try again.";return;
    }
    NSString *data=[docs stringByAppendingPathComponent:@"Saves"];
    [[NSFileManager defaultManager] createDirectoryAtPath:data withIntermediateDirectories:YES attributes:nil error:nil];
    _started=YES;_status.hidden=YES;_start.hidden=YES;
    _game=[BLGameView new];_game.multipleTouchEnabled=YES;
    CAMetalLayer *layer=(CAMetalLayer*)_game.layer;layer.opaque=YES;layer.framebufferOnly=NO;layer.allowsNextDrawableTimeout=YES;
    [self.view addSubview:_game];
    // Buttons are direct siblings: blank overlay regions must pass touches through to game.
    _controls=[BLControls new];[self.view addSubview:_controls];
    NSArray *labels=@[@"A",@"W",@"S",@"D",@"Use",@"Jump",@"Feed",@"Fire",@"Alt",@"Menu",@"Ctrl",@"Reload",@"Tab"];
    NSInteger ids[]={kVK_ANSI_A,kVK_ANSI_W,kVK_ANSI_S,kVK_ANSI_D,kVK_ANSI_E,kVK_Space,kVK_ANSI_F,1000,1001,kVK_Escape,kVK_Control,kVK_ANSI_R,kVK_Tab};
    for(NSUInteger i=0;i<labels.count;i++)[_controls addSubview:[self control:labels[i] tag:ids[i]]];
    bl_ios_attach_layer(layer,(uint32_t)self.view.window.screen.maximumFramesPerSecond);
    [self relayout];
    _layoutTimer=[CADisplayLink displayLinkWithTarget:self selector:@selector(relayout)];[_layoutTimer addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    setenv("BL_DATA_DIR",data.fileSystemRepresentation,1);setenv("BL_WINDOW","1",1);setenv("BL_AUDIO","1",1);
    setenv("BL_FPS_MAX","60",1);setenv("BL_UPSCALER","none",1);setenv("BL_UPSCALER_QUALITY","native",1);
    const char *off[]={"BL_FRAMEGEN","BL_HDR","BL_DEEP_COLOR","BL_AO","BL_SSR","BL_GI","BL_SSIL","BL_SSS","BL_FOG","BL_SHADOWS","BL_UPSCALE","BL_REMODEL","BL_ROUND","BL_SKIN_DETAIL","BL_REBAKE","BL_FULL_TEXTURES","BL_DOF","BL_MBLUR","BL_WET","BL_MIST","BL_GLARE","BL_EXPOSURE","BL_BLOOM","BL_SHARPEN","BL_COMPASS"};
    for(unsigned i=0;i<sizeof off/sizeof off[0];i++)setenv(off[i],"0",1);
    void (^completion)(int)=^(int rc){
        self->_game.hidden=YES;self->_controls.hidden=YES;
        [self->_layoutTimer invalidate];self->_status.hidden=NO;self->_status.text=[NSString stringWithFormat:@"Runtime finished (%d). Relaunch the app to restart.",rc];
    };
    void *session=(__bridge_retained void*)@{@"root":root,@"completion":[completion copy]};
    pthread_attr_t attr;pthread_attr_init(&attr);pthread_attr_setstacksize(&attr,8u<<20);
    pthread_attr_setdetachstate(&attr,PTHREAD_CREATE_DETACHED);
    pthread_t thread;int err=pthread_create(&thread,&attr,game_worker,session);pthread_attr_destroy(&attr);
    if(err){CFBridgingRelease(session);completion(err);}
}
@end

@implementation BLControls
- (UIView*)hitTest:(CGPoint)p withEvent:(UIEvent*)event { UIView *v=[super hitTest:p withEvent:event];return v==self?nil:v; }
@end

@interface BLSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic,strong) UIWindow *window;
@end
@implementation BLSceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    (void)session;(void)options;
    if(![scene isKindOfClass:UIWindowScene.class])return;
    self.window=[[UIWindow alloc] initWithWindowScene:(UIWindowScene*)scene];
    self.window.rootViewController=[BLController new];[self.window makeKeyAndVisible];
}
- (void)sceneWillResignActive:(UIScene*)scene { (void)scene;bl_ios_set_active(0); }
- (void)sceneDidBecomeActive:(UIScene*)scene { (void)scene;bl_ios_set_active(1); }
@end
@interface BLAppDelegate : UIResponder <UIApplicationDelegate> @end
@implementation BLAppDelegate
- (BOOL)application:(UIApplication*)app didFinishLaunchingWithOptions:(NSDictionary*)options {
    (void)options; app.idleTimerDisabled=YES; return YES;
}
@end
int main(int argc,char **argv) {
    @autoreleasepool { return UIApplicationMain(argc,argv,nil,NSStringFromClass(BLAppDelegate.class)); }
}
