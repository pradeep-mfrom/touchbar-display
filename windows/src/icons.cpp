#include "icons.h"

#include <windows.h>
#include <gdiplus.h>
#include <cmath>

using namespace Gdiplus;

static ULONG_PTR gdiplusToken = 0;
static bool gdiplusReady = false;

static bool EnsureGdiplus() {
    if (gdiplusReady) { return true; }
    GdiplusStartupInput input;
    if (GdiplusStartup(&gdiplusToken, &input, NULL) == Ok) {
        gdiplusReady = true;
    }
    return gdiplusReady;
}

static void DrawSun(Graphics &graphics, Pen &pen, SolidBrush &brush, bool high) {
    const REAL discRadius = high ? 3.1f : 2.5f;
    const REAL inner = 5.3f;
    const REAL outer = high ? 9.2f : 7.0f;
    graphics.FillEllipse(&brush, -discRadius, -discRadius, discRadius * 2.0f, discRadius * 2.0f);
    const REAL pi = 3.14159265358979323846f;
    for (int i = 0; i < 8; i++) {
        REAL angle = (pi / 4.0f) * (REAL)i;
        graphics.DrawLine(&pen,
            (REAL)cosf(angle) * inner, (REAL)sinf(angle) * inner,
            (REAL)cosf(angle) * outer, (REAL)sinf(angle) * outer);
    }
}

static void DrawSpeaker(Graphics &graphics, SolidBrush &brush, Pen &outlinePen) {
    PointF points[6] = {
        PointF(-8.2f, -2.4f), PointF(-4.5f, -2.4f), PointF(-0.8f, -6.4f),
        PointF(-0.8f, 6.4f), PointF(-4.5f, 2.4f), PointF(-8.2f, 2.4f)
    };
    graphics.FillPolygon(&brush, points, 6);
    graphics.DrawPolygon(&outlinePen, points, 6);
}

static void DrawSoundWave(Graphics &graphics, Pen &pen, REAL radius) {
    graphics.DrawArc(&pen, -radius, -radius, radius * 2.0f, radius * 2.0f, -45.0f, 90.0f);
}

static void DrawSkip(Graphics &graphics, SolidBrush &brush, Pen &outlinePen, Pen &barPen, bool next) {
    if (!next) {
        graphics.DrawLine(&barPen, -7.5f, -5.2f, -7.5f, 5.2f);
        PointF points[3] = {PointF(5.0f, -6.4f), PointF(-4.2f, 0.0f), PointF(5.0f, 6.4f)};
        graphics.FillPolygon(&brush, points, 3);
        graphics.DrawPolygon(&outlinePen, points, 3);
    } else {
        graphics.DrawLine(&barPen, 7.5f, -5.2f, 7.5f, 5.2f);
        PointF points[3] = {PointF(-5.0f, -6.4f), PointF(4.2f, 0.0f), PointF(-5.0f, 6.4f)};
        graphics.FillPolygon(&brush, points, 3);
        graphics.DrawPolygon(&outlinePen, points, 3);
    }
}

extern "C" void tbc_draw_icon(void *hdcPointer, int icon, int centerX, int centerY,
                              int sizePx, unsigned int rgb) {
    if (icon == TBC_ICON_NONE || sizePx <= 0 || !EnsureGdiplus()) { return; }
    HDC hdc = (HDC)hdcPointer;
    Graphics graphics(hdc);
    graphics.SetSmoothingMode(SmoothingModeAntiAlias);
    graphics.SetPixelOffsetMode(PixelOffsetModeHighQuality);
    graphics.SetCompositingQuality(CompositingQualityHighQuality);
    GraphicsState state = graphics.Save();
    graphics.TranslateTransform((REAL)centerX, (REAL)centerY);
    graphics.ScaleTransform((REAL)sizePx / 24.0f, (REAL)sizePx / 24.0f);

    Color color(255, (BYTE)((rgb >> 16) & 0xFF), (BYTE)((rgb >> 8) & 0xFF), (BYTE)(rgb & 0xFF));
    SolidBrush brush(color);
    Pen pen(color, 1.95f);
    pen.SetLineCap(LineCapRound, LineCapRound, DashCapRound);
    pen.SetLineJoin(LineJoinRound);
    Pen outlinePen(color, 1.15f);
    outlinePen.SetLineCap(LineCapRound, LineCapRound, DashCapRound);
    outlinePen.SetLineJoin(LineJoinRound);
    Pen barPen(color, 2.4f);
    barPen.SetLineCap(LineCapRound, LineCapRound, DashCapRound);

    switch (icon) {
        case TBC_ICON_BRIGHTNESS_DOWN:
        case TBC_ICON_BRIGHTNESS_UP:
            DrawSun(graphics, pen, brush, icon == TBC_ICON_BRIGHTNESS_UP);
            break;
        case TBC_ICON_MUTE:
            DrawSpeaker(graphics, brush, outlinePen);
            graphics.DrawLine(&pen, 2.6f, -3.5f, 8.3f, 3.5f);
            graphics.DrawLine(&pen, 8.3f, -3.5f, 2.6f, 3.5f);
            break;
        case TBC_ICON_VOLUME_DOWN:
            DrawSpeaker(graphics, brush, outlinePen);
            DrawSoundWave(graphics, pen, 5.4f);
            break;
        case TBC_ICON_VOLUME_UP:
            DrawSpeaker(graphics, brush, outlinePen);
            DrawSoundWave(graphics, pen, 5.0f);
            DrawSoundWave(graphics, pen, 8.3f);
            break;
        case TBC_ICON_PREV:
            DrawSkip(graphics, brush, outlinePen, barPen, false);
            break;
        case TBC_ICON_PLAY: {
            PointF points[3] = {PointF(-8.4f, -6.4f), PointF(-1.6f, 0.0f), PointF(-8.4f, 6.4f)};
            graphics.FillPolygon(&brush, points, 3);
            graphics.DrawPolygon(&outlinePen, points, 3);
            graphics.DrawLine(&barPen, 2.4f, -5.2f, 2.4f, 5.2f);
            graphics.DrawLine(&barPen, 6.8f, -5.2f, 6.8f, 5.2f);
            break;
        }
        case TBC_ICON_NEXT:
            DrawSkip(graphics, brush, outlinePen, barPen, true);
            break;
        default:
            break;
    }

    graphics.Restore(state);
}
