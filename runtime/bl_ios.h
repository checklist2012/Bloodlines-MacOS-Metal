#pragma once
#include <stdint.h>
#ifdef __OBJC__
@class CAMetalLayer;
void bl_ios_attach_layer(CAMetalLayer *layer, uint32_t refresh_rate);
#endif
void bl_ios_set_active(int active);
int bl_ios_active(void);
int bl_ios_captured(void);
void bl_ios_enqueue_key(uint16_t mac, int down);
void bl_ios_enqueue_button(int button, int down);
void bl_ios_enqueue_motion(int dx, int dy);
void bl_ios_enqueue_position(uint32_t x, uint32_t y);
void bl_ios_guest_size(uint32_t *w, uint32_t *h);
void bl_ios_audio_session_start(void);
