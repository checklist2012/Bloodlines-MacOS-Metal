#pragma once
#include <TargetConditionals.h>
#if TARGET_OS_IOS
// Legacy internal key IDs shared by the existing gamepad mapper, not UIKit HID codes.
enum {
    kVK_ANSI_A=0, kVK_ANSI_S=1, kVK_ANSI_D=2, kVK_ANSI_F=3, kVK_ANSI_Z=6,
    kVK_ANSI_C=8, kVK_ANSI_W=13, kVK_ANSI_E=14, kVK_ANSI_R=15,
    kVK_ANSI_K=40, kVK_ANSI_L=37, kVK_Return=36, kVK_Tab=48, kVK_Space=49,
    kVK_Escape=53, kVK_Shift=56, kVK_Control=59,
    kVK_LeftArrow=123, kVK_RightArrow=124, kVK_DownArrow=125, kVK_UpArrow=126
};
#else
#include <Carbon/Carbon.h>
#endif
