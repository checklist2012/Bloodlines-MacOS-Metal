#include <stdint.h>
// Virtual modes are deliberately independent of the iPad's physical screen size.
// The UIKit view letterboxes the game drawable.
static const uint32_t modes[][2]={{640,480},{800,600},{1024,768},{1280,720},{1280,960}};
void bl_screen_size(uint32_t *w,uint32_t *h) { *w=1280;*h=960; }
int bl_display_mode_count(void) { return sizeof modes/sizeof modes[0]; }
int bl_display_mode(int i,uint32_t *w,uint32_t *h) {
    if(i<0||i>=bl_display_mode_count()) return 0;
    *w=modes[i][0];*h=modes[i][1];return 1;
}
