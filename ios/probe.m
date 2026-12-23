#import <UIKit/UIKit.h>
#import <Metal/Metal.h>
#include "bl_vm.h"
#include <unistd.h>
#include <stdlib.h>
#include <string.h>

// The isolated probe intentionally relies on the system crash reporter instead of
// the game runtime's diagnostic handlers; it links the actual VM and LLasm thunks.
void bl_crash_install(void) {}
extern void c_bl_probe_add(void *cpu);
extern void bl_probe_add(void *cpu);
extern void bl_probe_std(void *cpu);

static NSString *run(void) {
    id<MTLDevice> gpu=MTLCreateSystemDefaultDevice();
    BOOL metal4=[gpu supportsFamily:MTLGPUFamilyMetal4];
    BOOL bc=[gpu supportsBCTextureCompression];
    setenv("BL_HEAP_TRACE","1",1);
    bl_vm_init();
    uint32_t g=bl_guest_malloc(4096);
    if(!g||bl_h2g(bl_g2h(g))!=g)return @"FAIL: guest heap allocation";
    memset(bl_g2h(g),0x51,4096);bl_guest_free(g);
    uint32_t arg=35;
    void *cpu=bl_cpu_new(1u<<20);
    uint64_t address=(uint64_t)(uintptr_t)bl_probe_add;
    if(address<bl_ptrofs||address-bl_ptrofs>UINT32_MAX)return @"FAIL: code outside guest window";
    uint32_t direct=bl_call_cdecl(cpu,c_bl_probe_add,1,&arg);
    uint32_t indirect=bl_call_guest(cpu,bl_h2g(bl_probe_add),BL_CDECL,0,1,&arg);
    uint32_t std=bl_call_guest(cpu,bl_h2g(bl_probe_std),BL_STDCALL,0,1,&arg);
    bl_cpu_free(cpu);
    return [NSString stringWithFormat:@"%@\nMetal 4: %@\nBC textures: %@\nPage size: %d\nGuest base: 0x%llx\nLLasm cdecl %u, indirect %u, stdcall %u",
        direct==42&&indirect==42&&std==42&&metal4?@"PASS: preliminary probe":@"FAIL: probe",
        metal4?@"yes":@"no",bc?@"yes":@"no",getpagesize(),(unsigned long long)bl_ptrofs,direct,indirect,std];
}
@interface ProbeSceneDelegate : UIResponder<UIWindowSceneDelegate>
@property(nonatomic,strong) UIWindow *window;
@end
@implementation ProbeSceneDelegate
- (void)scene:(UIScene*)scene willConnectToSession:(UISceneSession*)session options:(UISceneConnectionOptions*)options {
    (void)session;(void)options;
    if(![scene isKindOfClass:UIWindowScene.class])return;
    self.window=[[UIWindow alloc] initWithWindowScene:(UIWindowScene*)scene];
    UIViewController *vc=[UIViewController new];vc.view.backgroundColor=UIColor.systemBackgroundColor;
    UILabel *label=[UILabel new];label.numberOfLines=0;label.textAlignment=NSTextAlignmentCenter;label.text=@"Testing native runtime…";
    label.translatesAutoresizingMaskIntoConstraints=NO;[vc.view addSubview:label];
    [NSLayoutConstraint activateConstraints:@[[label.centerXAnchor constraintEqualToAnchor:vc.view.centerXAnchor],[label.centerYAnchor constraintEqualToAnchor:vc.view.centerYAnchor],[label.widthAnchor constraintLessThanOrEqualToAnchor:vc.view.widthAnchor multiplier:.9]]];
    self.window.rootViewController=vc;[self.window makeKeyAndVisible];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        NSString *result=run();NSLog(@"%@",result);dispatch_async(dispatch_get_main_queue(),^{label.text=result;});
    });
}
@end
@interface ProbeDelegate : UIResponder<UIApplicationDelegate> @end
@implementation ProbeDelegate @end
int main(int argc,char **argv) { @autoreleasepool { return UIApplicationMain(argc,argv,nil,NSStringFromClass(ProbeDelegate.class)); } }
