#ifndef TBC_ICONS_H
#define TBC_ICONS_H

#ifdef __cplusplus
extern "C" {
#endif

enum TbcIcon {
    TBC_ICON_NONE = 0,
    TBC_ICON_BRIGHTNESS_DOWN,
    TBC_ICON_BRIGHTNESS_UP,
    TBC_ICON_MUTE,
    TBC_ICON_VOLUME_DOWN,
    TBC_ICON_VOLUME_UP,
    TBC_ICON_PREV,
    TBC_ICON_PLAY,
    TBC_ICON_NEXT
};

void tbc_draw_icon(void *hdc, int icon, int centerX, int centerY, int sizePx, unsigned int rgb);

#ifdef __cplusplus
}
#endif

#endif
