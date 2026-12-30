#include <gtk/gtk.h>
#include <gdk/gdkx.h>
#include <cairo.h>
#include <pango/pangocairo.h>
#include <X11/Xlib.h>
#include <X11/keysym.h>
#include <X11/XF86keysym.h>
#include <X11/extensions/XTest.h>
#include <X11/extensions/shape.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <fcntl.h>
#include <sys/file.h>
#include <unistd.h>

#define APP_NAME "TouchBar Controls"
#define APP_ID "local.touchbarcontrols.linux"
#define MAX_BUTTONS 16
#define A1990_SCREEN_PX 2880.0
#define A1990_TOUCHBAR_PX 2170.0
#define A2338_SCREEN_PX 2560.0
#define A2338_TOUCHBAR_PX 2008.0
#define TOUCHBAR_HEIGHT_PX 60.0
#define A1990_CALIBRATED_WIDTH_PT 1085.0

enum {
    ROW_MEDIA = 0,
    ROW_FUNCTION_KEYS = 1
};

enum {
    A_ESC = 1,
    A_FN,
    A_BRI_DOWN,
    A_BRI_UP,
    A_MUTE,
    A_VOL_DOWN,
    A_VOL_UP,
    A_PREV,
    A_PLAY,
    A_NEXT,
    A_F1,
    A_F2,
    A_F3,
    A_F4,
    A_F5,
    A_F6,
    A_F7,
    A_F8,
    A_F9,
    A_F10,
    A_F11,
    A_F12
};

enum {
    ICON_NONE = 0,
    ICON_BRIGHTNESS_DOWN,
    ICON_BRIGHTNESS_UP,
    ICON_MUTE,
    ICON_VOLUME_DOWN,
    ICON_VOLUME_UP,
    ICON_PREV,
    ICON_PLAY,
    ICON_NEXT
};

typedef struct {
    const char *label;
    int action;
} ButtonDef;

typedef struct {
    const char *model;
    double screenWidthPx;
    double touchBarWidthPx;
} Calibration;

typedef struct {
    GtkApplication *application;
    GtkWidget *window;
    GtkWidget *area;
    GtkWidget *contextMenu;
    GdkDisplay *display;
    GdkMonitor *monitor;
    Display *xdisplay;
    int spareKeycode;
    int row;
    ButtonDef buttons[MAX_BUTTONS];
    GdkRectangle buttonRects[MAX_BUTTONS];
    int buttonCount;
    GdkRectangle monitorGeometry;
    GdkRectangle workArea;
    int width;
    int height;
    int bezel;
    int contentX;
    int contentY;
    int contentWidth;
    int contentHeight;
    int cornerRadius;
    int gap;
    int margin;
    int windowX;
    int windowY;
    int hover;
    int pressed;
    Calibration calibration;
} App;

static const ButtonDef kMediaButtons[] = {
    {"esc", A_ESC},
    {"Fn", A_FN},
    {"Brightness down", A_BRI_DOWN},
    {"Brightness up", A_BRI_UP},
    {"Mute", A_MUTE},
    {"Volume down", A_VOL_DOWN},
    {"Volume up", A_VOL_UP},
    {"Previous", A_PREV},
    {"Play / pause", A_PLAY},
    {"Next", A_NEXT}
};

static const char *const kFunctionLabels[12] = {
    "F1", "F2", "F3", "F4", "F5", "F6",
    "F7", "F8", "F9", "F10", "F11", "F12"
};

static void BuildButtons(App *app) {
    app->buttonCount = 0;
    if (app->row == ROW_MEDIA) {
        for (size_t i = 0; i < G_N_ELEMENTS(kMediaButtons); i++) {
            app->buttons[app->buttonCount++] = kMediaButtons[i];
        }
        return;
    }
    app->buttons[app->buttonCount++] = (ButtonDef){"esc", A_ESC};
    app->buttons[app->buttonCount++] = (ButtonDef){"Fn", A_FN};
    for (int i = 0; i < 12; i++) {
        app->buttons[app->buttonCount++] = (ButtonDef){kFunctionLabels[i], A_F1 + i};
    }
}

static Calibration DetectCalibration(void) {
    Calibration calibration = {"A1990 (MacBookPro15,1)", A1990_SCREEN_PX, A1990_TOUCHBAR_PX};
    FILE *file = fopen("/sys/class/dmi/id/product_name", "r");
    if (file) {
        char model[128] = {0};
        if (fgets(model, sizeof(model), file)) {
            for (char *p = model; *p; p++) {
                if (*p == '\n' || *p == '\r' || *p == ' ' || *p == '\t') { *p = '\0'; break; }
            }
            if (strcmp(model, "MacBookPro17,1") == 0 || strcmp(model, "Mac14,7") == 0) {
                calibration = (Calibration){"A2338 (MacBookPro17,1 / Mac14,7)", A2338_SCREEN_PX, A2338_TOUCHBAR_PX};
            }
        }
        fclose(file);
    }
    return calibration;
}

static void ComputeButtonRects(App *app) {
    app->gap = (int)llround(app->contentHeight * 0.055);
    app->margin = (int)llround(app->contentHeight * 0.05);
    if (app->gap < 2) { app->gap = 2; }
    if (app->margin < 1) { app->margin = 1; }
    int available = app->contentWidth - app->gap * (app->buttonCount - 1);
    int buttonWidth = available / app->buttonCount;
    int top = app->contentY + app->margin;
    int bottom = app->contentY + app->contentHeight - app->margin;
    int x = app->contentX;
    for (int i = 0; i < app->buttonCount; i++) {
        app->buttonRects[i] = (GdkRectangle){x, top, buttonWidth, bottom - top};
        x += buttonWidth + app->gap;
    }
    app->buttonRects[app->buttonCount - 1].width =
        app->contentX + app->contentWidth - app->buttonRects[app->buttonCount - 1].x;
}

static void ComputeLayout(App *app) {
    app->contentWidth = (int)llround(app->monitorGeometry.width *
        (app->calibration.touchBarWidthPx / app->calibration.screenWidthPx));
    app->contentHeight = (int)llround(app->contentWidth *
        (TOUCHBAR_HEIGHT_PX / app->calibration.touchBarWidthPx));
    app->bezel = (int)llround(app->contentWidth * (6.0 / A1990_CALIBRATED_WIDTH_PT));
    app->width = app->contentWidth + app->bezel * 2;
    app->height = app->contentHeight + app->bezel;
    app->cornerRadius = (int)llround(app->contentWidth * (9.0 / A1990_CALIBRATED_WIDTH_PT));
    app->contentX = app->bezel;
    app->contentY = app->bezel;
    app->windowX = app->monitorGeometry.x + (app->monitorGeometry.width - app->width) / 2;
    app->windowY = app->workArea.y + app->workArea.height - app->height;
    ComputeButtonRects(app);
}

static void PositionWindow(App *app) {
    if (app->window) {
        gtk_window_move(GTK_WINDOW(app->window), app->windowX, app->windowY);
    }
}

static int HitTest(const App *app, int x, int y) {
    for (int i = 0; i < app->buttonCount; i++) {
        if (x >= app->buttonRects[i].x && x < app->buttonRects[i].x + app->buttonRects[i].width &&
            y >= app->buttonRects[i].y && y < app->buttonRects[i].y + app->buttonRects[i].height) {
            return i;
        }
    }
    return -1;
}

static int FindSpareKeycode(Display *display) {
    int minimum = 0, maximum = 0;
    XDisplayKeycodes(display, &minimum, &maximum);
    int perKeycode = 0;
    KeySym *mapping = XGetKeyboardMapping(display, minimum, maximum - minimum + 1, &perKeycode);
    if (!mapping) { return 0; }
    int spare = 0;
    for (int keycode = maximum; keycode >= minimum; keycode--) {
        gboolean unused = TRUE;
        for (int column = 0; column < perKeycode; column++) {
            if (mapping[(keycode - minimum) * perKeycode + column] != NoSymbol) {
                unused = FALSE;
                break;
            }
        }
        if (unused) { spare = keycode; break; }
    }
    XFree(mapping);
    return spare;
}

static void SendKeysym(App *app, KeySym keysym) {
    if (!app->xdisplay || keysym == NoSymbol) { return; }
    KeyCode keycode = XKeysymToKeycode(app->xdisplay, keysym);
    gboolean remapped = FALSE;
    if (!keycode && app->spareKeycode) {
        KeySym symbols[2] = {keysym, keysym};
        XChangeKeyboardMapping(app->xdisplay, app->spareKeycode, 2, symbols, 1);
        XSync(app->xdisplay, False);
        keycode = (KeyCode)app->spareKeycode;
        remapped = TRUE;
    }
    if (!keycode) {
        fprintf(stderr, "TouchBar Controls: no keycode for keysym 0x%lx\n", (unsigned long)keysym);
        return;
    }
    XTestFakeKeyEvent(app->xdisplay, keycode, True, CurrentTime);
    XTestFakeKeyEvent(app->xdisplay, keycode, False, CurrentTime);
    XFlush(app->xdisplay);
    if (remapped) {
        g_usleep(20000);
        KeySym none[2] = {NoSymbol, NoSymbol};
        XChangeKeyboardMapping(app->xdisplay, app->spareKeycode, 2, none, 1);
        XSync(app->xdisplay, False);
    }
}

static KeySym KeysymForAction(int action) {
    switch (action) {
        case A_ESC: return XK_Escape;
        case A_BRI_DOWN: return XF86XK_MonBrightnessDown;
        case A_BRI_UP: return XF86XK_MonBrightnessUp;
        case A_MUTE: return XF86XK_AudioMute;
        case A_VOL_DOWN: return XF86XK_AudioLowerVolume;
        case A_VOL_UP: return XF86XK_AudioRaiseVolume;
        case A_PREV: return XF86XK_AudioPrev;
        case A_PLAY: return XF86XK_AudioPlay;
        case A_NEXT: return XF86XK_AudioNext;
        default:
            if (action >= A_F1 && action <= A_F12) {
                return (KeySym)(XK_F1 + (action - A_F1));
            }
            return NoSymbol;
    }
}

static int IconForAction(int action) {
    switch (action) {
        case A_BRI_DOWN: return ICON_BRIGHTNESS_DOWN;
        case A_BRI_UP: return ICON_BRIGHTNESS_UP;
        case A_MUTE: return ICON_MUTE;
        case A_VOL_DOWN: return ICON_VOLUME_DOWN;
        case A_VOL_UP: return ICON_VOLUME_UP;
        case A_PREV: return ICON_PREV;
        case A_PLAY: return ICON_PLAY;
        case A_NEXT: return ICON_NEXT;
        default: return ICON_NONE;
    }
}

static void BeginIcon(cairo_t *cr) {
    cairo_set_source_rgb(cr, 248.0 / 255.0, 248.0 / 255.0, 250.0 / 255.0);
    cairo_set_line_width(cr, 1.95);
    cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND);
    cairo_set_line_join(cr, CAIRO_LINE_JOIN_ROUND);
}

static void FillCircle(cairo_t *cr, double radius) {
    cairo_arc(cr, 0, 0, radius, 0, 2.0 * M_PI);
    cairo_fill(cr);
}

static void FillAndRound(cairo_t *cr, double strokeWidth) {
    double previous = cairo_get_line_width(cr);
    cairo_fill_preserve(cr);
    cairo_set_line_width(cr, strokeWidth);
    cairo_stroke(cr);
    cairo_set_line_width(cr, previous);
}

static void DrawCapsule(cairo_t *cr, double x, double top, double bottom, double width) {
    double previous = cairo_get_line_width(cr);
    cairo_set_line_width(cr, width);
    cairo_move_to(cr, x, top + width / 2.0);
    cairo_line_to(cr, x, bottom - width / 2.0);
    cairo_stroke(cr);
    cairo_set_line_width(cr, previous);
}

static void DrawSpeaker(cairo_t *cr) {
    cairo_move_to(cr, -8.2, -2.4);
    cairo_line_to(cr, -4.5, -2.4);
    cairo_line_to(cr, -0.8, -6.4);
    cairo_line_to(cr, -0.8, 6.4);
    cairo_line_to(cr, -4.5, 2.4);
    cairo_line_to(cr, -8.2, 2.4);
    cairo_close_path(cr);
    FillAndRound(cr, 1.15);
}

static void DrawSoundWave(cairo_t *cr, double radius) {
    cairo_arc(cr, 0, 0, radius, -M_PI / 4.0, M_PI / 4.0);
    cairo_stroke(cr);
}

static void DrawSkip(cairo_t *cr, gboolean next) {
    if (!next) {
        DrawCapsule(cr, -7.5, -6.4, 6.4, 2.4);
        cairo_move_to(cr, 5.0, -6.4);
        cairo_line_to(cr, -4.2, 0);
        cairo_line_to(cr, 5.0, 6.4);
        cairo_close_path(cr);
        FillAndRound(cr, 1.25);
    } else {
        DrawCapsule(cr, 7.5, -6.4, 6.4, 2.4);
        cairo_move_to(cr, -5.0, -6.4);
        cairo_line_to(cr, 4.2, 0);
        cairo_line_to(cr, -5.0, 6.4);
        cairo_close_path(cr);
        FillAndRound(cr, 1.25);
    }
}

static void DrawIcon(cairo_t *cr, int icon, double centerX, double centerY, double size) {
    if (icon == ICON_NONE) { return; }
    cairo_save(cr);
    cairo_translate(cr, centerX, centerY);
    cairo_scale(cr, size / 24.0, size / 24.0);
    BeginIcon(cr);

    switch (icon) {
        case ICON_BRIGHTNESS_DOWN:
        case ICON_BRIGHTNESS_UP: {
            gboolean high = icon == ICON_BRIGHTNESS_UP;
            FillCircle(cr, high ? 3.1 : 2.5);
            double inner = 5.3;
            double outer = high ? 9.2 : 7.0;
            for (int i = 0; i < 8; i++) {
                double angle = (M_PI / 4.0) * i;
                cairo_move_to(cr, cos(angle) * inner, sin(angle) * inner);
                cairo_line_to(cr, cos(angle) * outer, sin(angle) * outer);
            }
            cairo_stroke(cr);
            break;
        }
        case ICON_MUTE:
            DrawSpeaker(cr);
            cairo_move_to(cr, 2.6, -3.5);
            cairo_line_to(cr, 8.3, 3.5);
            cairo_move_to(cr, 8.3, -3.5);
            cairo_line_to(cr, 2.6, 3.5);
            cairo_stroke(cr);
            break;
        case ICON_VOLUME_DOWN:
            DrawSpeaker(cr);
            DrawSoundWave(cr, 5.4);
            break;
        case ICON_VOLUME_UP:
            DrawSpeaker(cr);
            DrawSoundWave(cr, 5.0);
            DrawSoundWave(cr, 8.3);
            break;
        case ICON_PREV:
            DrawSkip(cr, FALSE);
            break;
        case ICON_PLAY:
            cairo_move_to(cr, -8.4, -6.4);
            cairo_line_to(cr, -1.6, 0);
            cairo_line_to(cr, -8.4, 6.4);
            cairo_close_path(cr);
            FillAndRound(cr, 1.25);
            DrawCapsule(cr, 2.4, -6.4, 6.4, 2.4);
            DrawCapsule(cr, 6.8, -6.4, 6.4, 2.4);
            break;
        case ICON_NEXT:
            DrawSkip(cr, TRUE);
            break;
        default:
            break;
    }

    cairo_restore(cr);
}

static void PerformAction(App *app, int action) {
    if (action == A_FN) {
        app->row = app->row == ROW_MEDIA ? ROW_FUNCTION_KEYS : ROW_MEDIA;
        BuildButtons(app);
        ComputeButtonRects(app);
        app->hover = -1;
        gtk_widget_queue_draw(app->area);
        return;
    }
    SendKeysym(app, KeysymForAction(action));
}

static void RoundedRectangle(cairo_t *cr, double x, double y, double width, double height, double radius) {
    double r = radius;
    if (r > width / 2.0) { r = width / 2.0; }
    if (r > height / 2.0) { r = height / 2.0; }
    cairo_new_sub_path(cr);
    cairo_arc(cr, x + width - r, y + r, r, -M_PI / 2.0, 0);
    cairo_arc(cr, x + width - r, y + height - r, r, 0, M_PI / 2.0);
    cairo_arc(cr, x + r, y + height - r, r, M_PI / 2.0, M_PI);
    cairo_arc(cr, x + r, y + r, r, M_PI, 3.0 * M_PI / 2.0);
    cairo_close_path(cr);
}

static gboolean OnDraw(GtkWidget *widget, cairo_t *cr, gpointer userData) {
    (void)widget;
    App *app = userData;
    cairo_set_antialias(cr, CAIRO_ANTIALIAS_BEST);
    cairo_set_source_rgb(cr, 0, 0, 0);
    cairo_paint(cr);

    for (int i = 0; i < app->buttonCount; i++) {
        GdkRectangle rectangle = app->buttonRects[i];
        double red = 30.0 / 255.0, green = 30.0 / 255.0, blue = 32.0 / 255.0;
        if (app->row == ROW_FUNCTION_KEYS && app->buttons[i].action == A_FN) {
            red = 10.0 / 255.0; green = 132.0 / 255.0; blue = 255.0 / 255.0;
        }
        if (i == app->hover) { red = 58.0 / 255.0; green = 58.0 / 255.0; blue = 60.0 / 255.0; }
        if (i == app->pressed) { red = 78.0 / 255.0; green = 78.0 / 255.0; blue = 80.0 / 255.0; }
        double inset = (rectangle.height / 30.0) * 1.0;
        RoundedRectangle(cr, rectangle.x + inset, rectangle.y + inset,
            rectangle.width - inset * 2.0, rectangle.height - inset * 2.0,
            rectangle.height * 0.28);
        cairo_set_source_rgb(cr, red, green, blue);
        cairo_fill(cr);

        int icon = IconForAction(app->buttons[i].action);
        if (icon != ICON_NONE) {
            DrawIcon(cr, icon,
                rectangle.x + rectangle.width / 2.0,
                rectangle.y + rectangle.height / 2.0,
                (rectangle.height - 2.0 * inset) * 1.06);
        } else {
            PangoLayout *layout = pango_cairo_create_layout(cr);
            PangoFontDescription *font = pango_font_description_from_string("Sans Bold");
            pango_font_description_set_absolute_size(font, rectangle.height * 0.52 * PANGO_SCALE);
            pango_layout_set_font_description(layout, font);
            pango_layout_set_text(layout, app->buttons[i].label, -1);
            int textWidth = 0, textHeight = 0;
            pango_layout_get_pixel_size(layout, &textWidth, &textHeight);
            cairo_set_source_rgb(cr, 245.0 / 255.0, 245.0 / 255.0, 247.0 / 255.0);
            cairo_move_to(cr,
                rectangle.x + (rectangle.width - textWidth) / 2.0,
                rectangle.y + (rectangle.height - textHeight) / 2.0);
            pango_cairo_show_layout(cr, layout);
            g_object_unref(layout);
            pango_font_description_free(font);
        }
    }
    return FALSE;
}

static void ShowContextMenu(App *app, GdkEventButton *event) {
    if (!app->contextMenu) {
        app->contextMenu = gtk_menu_new();
        GtkWidget *quit = gtk_menu_item_new_with_label("Quit TouchBar Controls");
        g_signal_connect_swapped(quit, "activate", G_CALLBACK(g_application_quit), app->application);
        gtk_menu_shell_append(GTK_MENU_SHELL(app->contextMenu), quit);
        gtk_widget_show_all(app->contextMenu);
    }
    gtk_menu_popup_at_pointer(GTK_MENU(app->contextMenu), (GdkEvent *)event);
}

static gboolean OnButtonPress(GtkWidget *widget, GdkEventButton *event, gpointer userData) {
    App *app = userData;
    if (event->type != GDK_BUTTON_PRESS) { return FALSE; }
    if (event->button == 3) {
        ShowContextMenu(app, event);
        return TRUE;
    }
    if (event->button != 1) { return FALSE; }
    int hit = HitTest(app, (int)event->x, (int)event->y);
    if (hit >= 0) {
        app->pressed = hit;
        gtk_grab_add(widget);
        gtk_widget_queue_draw(widget);
        return TRUE;
    }
    return FALSE;
}

static gboolean OnButtonRelease(GtkWidget *widget, GdkEventButton *event, gpointer userData) {
    (void)widget;
    App *app = userData;
    if (event->button != 1) { return FALSE; }
    int pressed = app->pressed;
    app->pressed = -1;
    if (pressed >= 0) { gtk_grab_remove(app->area); }
    int hit = HitTest(app, (int)event->x, (int)event->y);
    if (pressed >= 0 && pressed == hit) {
        PerformAction(app, app->buttons[pressed].action);
    }
    gtk_widget_queue_draw(app->area);
    return TRUE;
}

static gboolean OnMotion(GtkWidget *widget, GdkEventMotion *event, gpointer userData) {
    App *app = userData;
    int hit = HitTest(app, (int)event->x, (int)event->y);
    if (hit != app->hover) {
        app->hover = hit;
        gtk_widget_queue_draw(widget);
    }
    return FALSE;
}

static gboolean OnLeave(GtkWidget *widget, GdkEventCrossing *event, gpointer userData) {
    (void)event;
    App *app = userData;
    if (app->hover != -1) {
        app->hover = -1;
        gtk_widget_queue_draw(widget);
    }
    return FALSE;
}

static void ApplyWindowShape(App *app) {
    if (!app->window || !app->xdisplay || !gtk_widget_get_realized(app->window)) { return; }
    GdkWindow *gdkWindow = gtk_widget_get_window(app->window);
    if (!gdkWindow) { return; }
    Window xid = gdk_x11_window_get_xid(gdkWindow);
    XWindowAttributes attributes;
    if (!XGetWindowAttributes(app->xdisplay, xid, &attributes)) { return; }
    int width = attributes.width;
    int height = attributes.height;
    int scale = gdk_window_get_scale_factor(gdkWindow);
    if (scale < 1) { scale = 1; }
    int radius = app->cornerRadius * scale;
    if (radius < 1) { radius = 1; }
    if (radius > height) { radius = height; }
    if (radius > width / 2) { radius = width / 2; }

    Pixmap mask = XCreatePixmap(app->xdisplay, xid, (unsigned int)width, (unsigned int)height, 1);
    if (!mask) { return; }
    GC gc = XCreateGC(app->xdisplay, mask, 0, NULL);
    XSetForeground(app->xdisplay, gc, 1);
    XFillRectangle(app->xdisplay, mask, gc, 0, 0, (unsigned int)width, (unsigned int)height);
    XSetForeground(app->xdisplay, gc, 0);
    XFillRectangle(app->xdisplay, mask, gc, 0, 0, (unsigned int)radius, (unsigned int)radius);
    XFillRectangle(app->xdisplay, mask, gc, (unsigned int)(width - radius), 0,
        (unsigned int)radius, (unsigned int)radius);
    XSetForeground(app->xdisplay, gc, 1);
    XFillArc(app->xdisplay, mask, gc, 0, 0, (unsigned int)(radius * 2),
        (unsigned int)(radius * 2), 0, 360 * 64);
    XFillArc(app->xdisplay, mask, gc, (unsigned int)(width - radius * 2), 0,
        (unsigned int)(radius * 2), (unsigned int)(radius * 2), 0, 360 * 64);
    XShapeCombineMask(app->xdisplay, xid, ShapeBounding, 0, 0, mask, ShapeSet);
    XFreeGC(app->xdisplay, gc);
    XFreePixmap(app->xdisplay, mask);
    XFlush(app->xdisplay);
}

static gboolean OnMap(GtkWidget *widget, GdkEvent *event, gpointer userData) {
    (void)widget;
    (void)event;
    ApplyWindowShape(userData);
    return FALSE;
}

static void OnSizeAllocate(GtkWidget *widget, GdkRectangle *allocation, gpointer userData) {
    (void)widget;
    (void)allocation;
    ApplyWindowShape(userData);
}

static void OnWindowDestroyed(GtkWidget *widget, gpointer userData) {
    (void)widget;
    App *app = userData;
    app->window = NULL;
    g_application_quit(G_APPLICATION(app->application));
}

static void ShowUnsupportedSessionError(App *app) {
    GtkWidget *dialog = gtk_message_dialog_new(NULL, GTK_DIALOG_MODAL, GTK_MESSAGE_ERROR,
        GTK_BUTTONS_CLOSE, "TouchBar Controls requires an X11 session");
    gtk_message_dialog_format_secondary_text(GTK_MESSAGE_DIALOG(dialog),
        "The window must be able to position itself at the bottom of the display and inject keys "
        "with XTest. Log out and choose \"Ubuntu on Xorg\" (or another X11 session) at the login "
        "screen, then start TouchBar Controls again.");
    gtk_dialog_run(GTK_DIALOG(dialog));
    gtk_widget_destroy(dialog);
    g_application_quit(G_APPLICATION(app->application));
}

static void OnActivate(GtkApplication *application, gpointer userData) {
    App *app = userData;
    if (app->window) {
        gtk_widget_show(app->window);
        PositionWindow(app);
        return;
    }

    GdkDisplay *display = gdk_display_get_default();
    const char *sessionType = g_getenv("XDG_SESSION_TYPE");
    if (!display || !GDK_IS_X11_DISPLAY(display) ||
        (sessionType && g_ascii_strcasecmp(sessionType, "x11") != 0)) {
        ShowUnsupportedSessionError(app);
        return;
    }
    app->display = display;
    app->xdisplay = gdk_x11_display_get_xdisplay(display);

    int eventBase = 0, errorBase = 0, major = 0, minor = 0;
    if (!XTestQueryExtension(app->xdisplay, &eventBase, &errorBase, &major, &minor)) {
        GtkWidget *dialog = gtk_message_dialog_new(NULL, GTK_DIALOG_MODAL, GTK_MESSAGE_ERROR,
            GTK_BUTTONS_CLOSE, "The XTest extension is unavailable");
        gtk_message_dialog_format_secondary_text(GTK_MESSAGE_DIALOG(dialog),
            "TouchBar Controls needs XTest to send the Esc, function, media, brightness, and "
            "volume keys. Enable the XTest extension in the X server and restart the app.");
        gtk_dialog_run(GTK_DIALOG(dialog));
        gtk_widget_destroy(dialog);
        g_application_quit(G_APPLICATION(app->application));
        return;
    }
    app->spareKeycode = FindSpareKeycode(app->xdisplay);

    app->monitor = gdk_display_get_primary_monitor(display);
    if (!app->monitor) { app->monitor = gdk_display_get_monitor(display, 0); }
    if (!app->monitor) {
        g_application_quit(G_APPLICATION(app->application));
        return;
    }
    gdk_monitor_get_geometry(app->monitor, &app->monitorGeometry);
    gdk_monitor_get_workarea(app->monitor, &app->workArea);
    app->calibration = DetectCalibration();
    app->row = ROW_MEDIA;
    BuildButtons(app);
    ComputeLayout(app);

    GtkCssProvider *provider = gtk_css_provider_new();
    gtk_css_provider_load_from_data(provider,
        "window { background-color: #000000; } drawing { background-color: #000000; }", -1, NULL);
    gtk_style_context_add_provider_for_screen(gdk_display_get_default_screen(display),
        GTK_STYLE_PROVIDER(provider), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);
    g_object_unref(provider);

    app->window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
    gtk_window_set_title(GTK_WINDOW(app->window), APP_NAME);
    gtk_window_set_decorated(GTK_WINDOW(app->window), FALSE);
    gtk_window_set_resizable(GTK_WINDOW(app->window), FALSE);
    gtk_window_set_skip_taskbar_hint(GTK_WINDOW(app->window), TRUE);
    gtk_window_set_skip_pager_hint(GTK_WINDOW(app->window), TRUE);
    gtk_window_set_accept_focus(GTK_WINDOW(app->window), FALSE);
    gtk_window_set_focus_on_map(GTK_WINDOW(app->window), FALSE);
    gtk_window_set_keep_above(GTK_WINDOW(app->window), TRUE);
    gtk_window_set_type_hint(GTK_WINDOW(app->window), GDK_WINDOW_TYPE_HINT_DOCK);
    gtk_window_stick(GTK_WINDOW(app->window));
    gtk_application_add_window(application, GTK_WINDOW(app->window));

    app->area = gtk_drawing_area_new();
    gtk_widget_set_size_request(app->area, app->width, app->height);
    gtk_widget_add_events(app->area,
        GDK_BUTTON_PRESS_MASK | GDK_BUTTON_RELEASE_MASK |
        GDK_POINTER_MOTION_MASK | GDK_LEAVE_NOTIFY_MASK);
    gtk_container_add(GTK_CONTAINER(app->window), app->area);
    g_signal_connect(app->area, "draw", G_CALLBACK(OnDraw), app);
    g_signal_connect(app->area, "button-press-event", G_CALLBACK(OnButtonPress), app);
    g_signal_connect(app->area, "button-release-event", G_CALLBACK(OnButtonRelease), app);
    g_signal_connect(app->area, "motion-notify-event", G_CALLBACK(OnMotion), app);
    g_signal_connect(app->area, "leave-notify-event", G_CALLBACK(OnLeave), app);
    g_signal_connect(app->window, "map-event", G_CALLBACK(OnMap), app);
    g_signal_connect(app->window, "size-allocate", G_CALLBACK(OnSizeAllocate), app);
    g_signal_connect(app->window, "destroy", G_CALLBACK(OnWindowDestroyed), app);

    gtk_window_set_default_size(GTK_WINDOW(app->window), app->width, app->height);
    gtk_widget_show_all(app->window);
    PositionWindow(app);
    ApplyWindowShape(app);
}

int main(int argc, char **argv) {
    g_set_prgname("touchbar-controls");
    g_set_application_name(APP_NAME);
    int lockFd = -1;
    const char *runtimeDirectory = g_getenv("XDG_RUNTIME_DIR");
    char lockPath[4096];
    if (runtimeDirectory && runtimeDirectory[0]) {
        snprintf(lockPath, sizeof(lockPath), "%s/touchbar-controls.lock", runtimeDirectory);
    } else {
        snprintf(lockPath, sizeof(lockPath), "/tmp/touchbar-controls-%u.lock", (unsigned int)getuid());
    }
    lockFd = open(lockPath, O_RDWR | O_CREAT, 0600);
    if (lockFd >= 0) {
        if (flock(lockFd, LOCK_EX | LOCK_NB) != 0) {
            close(lockFd);
            return 0;
        }
        char pidText[32];
        int length = snprintf(pidText, sizeof(pidText), "%ld\n", (long)getpid());
        if (length > 0) {
            if (ftruncate(lockFd, 0) != 0) { /* Non-fatal: the lock is still held. */ }
            if (write(lockFd, pidText, (size_t)length) < 0) { /* Non-fatal: diagnostics only. */ }
        }
    }
    App app;
    memset(&app, 0, sizeof(app));
    app.hover = -1;
    app.pressed = -1;
    app.application = gtk_application_new(APP_ID, G_APPLICATION_DEFAULT_FLAGS);
    g_signal_connect(app.application, "activate", G_CALLBACK(OnActivate), &app);
    int status = g_application_run(G_APPLICATION(app.application), argc, argv);
    g_object_unref(app.application);
    if (lockFd >= 0) { close(lockFd); }
    return status;
}
