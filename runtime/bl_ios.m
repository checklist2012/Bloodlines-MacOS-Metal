#import <UIKit/UIKit.h>
#import <QuartzCore/CAMetalLayer.h>
#include <stdatomic.h>
#include <pthread.h>
#include <time.h>
#include "bl_ios.h"
#include "bl_cocoa.h"
#include "bl_input.h"
#include "bl_platform_keys.h"

uint32_t bl_u32_PostMessageA_c(uint32_t h, uint32_t msg, uint32_t wp, uint32_t lp);
void bl_window_set_cursor(uint32_t h, int32_t x, int32_t y);
void bl_window_get_cursor(uint32_t h, int32_t *x, int32_t *y);
void bl_window_move_cursor(int32_t dx, int32_t dy);
int bl_window_cursor_hidden(void);
void bl_gc_init(void); void bl_gc_poll(int); void bl_gc_release(void);

static CAMetalLayer *surface;
static _Atomic uint32_t width=1024, height=768, refresh=60;
static _Atomic int active=1, captured=0;
static uint32_t hwnd, mouse_flags;
static unsigned char held[128], buttons[3];
static pthread_t game_thread;
static _Atomic int ready;
static uint64_t last_pump_ns;
enum { KEY, BUTTON, MOTION, POSITION, FOCUS };
struct event { int type,a,b; };
#define CAP 512
static struct event pending[CAP];
static unsigned head,tail;
static int overflow;
static pthread_mutex_t qlock=PTHREAD_MUTEX_INITIALIZER;

static void enqueue(int type,int a,int b) {
    pthread_mutex_lock(&qlock);
    if (head-tail == CAP) { tail=head; overflow=1; }
    pending[head++ % CAP]=(struct event){type,a,b};
    pthread_mutex_unlock(&qlock);
}
void bl_ios_attach_layer(CAMetalLayer *layer, uint32_t hz) {
    surface=layer; refresh=hz ? hz : 60;
}
void bl_ios_set_active(int value) { active=value; enqueue(FOCUS,value,0); }
int bl_ios_active(void) { return active; }
int bl_ios_captured(void) { return captured; }
void bl_ios_enqueue_key(uint16_t key,int down) { enqueue(KEY,key,down); }
void bl_ios_enqueue_button(int b,int down) { enqueue(BUTTON,b,down); }
void bl_ios_enqueue_motion(int dx,int dy) { enqueue(MOTION,dx,dy); }
void bl_ios_enqueue_position(uint32_t x,uint32_t y) { enqueue(POSITION,x,y); }
void bl_ios_guest_size(uint32_t *w,uint32_t *h) { *w=width; *h=height; }

CAMetalLayer *bl_cocoa_open_window(uint32_t w,uint32_t h,const char *title,uint32_t window) {
    (void)title; hwnd=window; width=w; height=h;
    game_thread=pthread_self(); ready=1; bl_gc_init();
    return surface;
}
void bl_cocoa_set_content_size(uint32_t w,uint32_t h) { width=w; height=h; }
int bl_cocoa_image_pixels(uint32_t *w,uint32_t *h) { bl_ios_guest_size(w,h); return surface!=nil; }
int bl_cocoa_refresh_rate(void) { return (int)refresh; }
float bl_cocoa_edr_headroom(void) { return 1; }
void bl_cocoa_capture_mouse(int on) { captured=on; }
void bl_cocoa_set_display_mode(int mode) { (void)mode; } // iPad is managed by UIKit
void bl_cocoa_set_fullscreen(int on) { (void)on; }

static const struct { uint8_t mac,dik,vk; } keys[]={
    {kVK_ANSI_A,0x1e,'A'},{kVK_ANSI_S,0x1f,'S'},{kVK_ANSI_D,0x20,'D'},
    {kVK_ANSI_F,0x21,'F'},{kVK_ANSI_Z,0x2c,'Z'},{kVK_ANSI_C,0x2e,'C'},
    {kVK_ANSI_W,0x11,'W'},{kVK_ANSI_E,0x12,'E'},{kVK_ANSI_R,0x13,'R'},
    {kVK_ANSI_K,0x25,'K'},{kVK_ANSI_L,0x26,'L'},{kVK_Return,0x1c,0x0d},
    {kVK_Tab,0x0f,9},{kVK_Space,0x39,32},{kVK_Escape,1,27},
    {kVK_Shift,0x2a,0x10},{kVK_Control,0x1d,0x11},
    {kVK_LeftArrow,0xcb,0x25},{kVK_RightArrow,0xcd,0x27},
    {kVK_DownArrow,0xd0,0x28},{kVK_UpArrow,0xc8,0x26}
};
void bl_cocoa_key(uint16_t mac,int down) {
    if(mac>=128 || held[mac]==!!down) return;
    for(unsigned i=0;i<sizeof keys/sizeof keys[0];++i) if(keys[i].mac==mac) {
        uint32_t dik=keys[i].dik,vk=keys[i].vk; held[mac]=!!down;
        bl_input_key(dik,down); bl_input_vk(vk,down);
        uint32_t lp=1|((dik&127)<<16)|((dik&128)?1u<<24:0)|(down?0:3u<<30);
        bl_u32_PostMessageA_c(hwnd,down?0x100:0x101,vk,lp);
        if(down && (vk==13 || vk==9 || vk==32 || (vk>='A'&&vk<='Z')))
            bl_u32_PostMessageA_c(hwnd,0x102,vk>='A'&&vk<='Z'?vk+32:vk,lp);
        return;
    }
}
static uint32_t cursor_lp(void) {
    int32_t x,y; bl_window_get_cursor(hwnd,&x,&y);
    return ((uint32_t)x&65535)|(((uint32_t)y&65535)<<16);
}
void bl_cocoa_button(int b,int down) {
    static const uint32_t flags[]={1,2,16}, msgs[]={0x201,0x204,0x207};
    if(b<0||b>2||buttons[b]==!!down) return;
    buttons[b]=!!down;
    mouse_flags=down?mouse_flags|flags[b]:mouse_flags&~flags[b]; bl_input_mouse_button(b,down);
    bl_u32_PostMessageA_c(hwnd,msgs[b]+!down,mouse_flags,cursor_lp());
}
void bl_cocoa_motion(int dx,int dy) {
    bl_input_mouse_move(dx,dy); bl_window_move_cursor(dx,dy);
    bl_u32_PostMessageA_c(hwnd,0x200,mouse_flags,cursor_lp());
}
void bl_cocoa_wheel(int dz) {
    bl_input_mouse_wheel(dz);
    bl_u32_PostMessageA_c(hwnd,0x20a,mouse_flags|((uint32_t)(uint16_t)dz<<16),cursor_lp());
}
static void release_all(void) {
    bl_gc_release();
    for(int k=0;k<128;k++) if(held[k]) bl_cocoa_key(k,0);
    for(int b=0;b<3;b++) if(buttons[b]) bl_cocoa_button(b,0);
}
int bl_cocoa_pump(void) {
    if(!ready||!pthread_equal(game_thread,pthread_self())) return 0;
    last_pump_ns=clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    @autoreleasepool {
        captured=active&&(bl_input_mouse_exclusive()||bl_window_cursor_hidden());
        struct event batch[CAP]; unsigned n=0; int lost;
        pthread_mutex_lock(&qlock);
        lost=overflow; overflow=0;
        while(tail!=head) batch[n++]=pending[tail++ % CAP];
        pthread_mutex_unlock(&qlock);
        if(lost) release_all();
        bl_input_tick((uint32_t)(NSProcessInfo.processInfo.systemUptime*1000));
        for(unsigned i=0;i<n;i++) {
            struct event e=batch[i];
            if(e.type==FOCUS) {
                if(!e.a) release_all();
                bl_u32_PostMessageA_c(hwnd,0x1c,e.a,0);
                bl_u32_PostMessageA_c(hwnd,e.a?0x07:0x08,0,0);
            } else if(active) {
                switch(e.type) {
                    case KEY: bl_cocoa_key(e.a,e.b); break;
                    case BUTTON: bl_cocoa_button(e.a,e.b); break;
                    case MOTION: bl_cocoa_motion(e.a,e.b); break;
                    case POSITION: bl_window_set_cursor(hwnd,e.a,e.b);
                        bl_u32_PostMessageA_c(hwnd,0x200,mouse_flags,cursor_lp()); break;
                }
            }
        }
        if(active) bl_gc_poll(captured);
        return n!=0;
    }
}
void bl_cocoa_pump_if_idle(void) {
    if(!ready||!pthread_equal(game_thread,pthread_self()))return;
    if(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)-last_pump_ns>=100000000ull)bl_cocoa_pump();
}
void bl_cocoa_script_input(unsigned long frame,uint32_t window) { (void)frame;(void)window; bl_cocoa_pump(); }
