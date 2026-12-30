#ifndef UNICODE
#define UNICODE
#endif
#ifndef _UNICODE
#define _UNICODE
#endif
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <windowsx.h>
#include <math.h>
#include <stdio.h>
#include <wchar.h>
#include "icons.h"

#define APP_TITLE L"TouchBar Controls"
#define MUTEX_NAME L"Local\\TouchBarControlsWindowsA1990"
#define IDM_EXIT 1001
#define MAX_BUTTONS 16
#define A1990_SCREEN_PX 2880.0
#define A1990_TOUCHBAR_PX 2170.0
#define A1990_TOUCHBAR_HEIGHT_PX 60.0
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

typedef struct {
    const wchar_t *label;
    int action;
} ButtonDef;

typedef struct {
    HWND hwnd;
    HFONT font;
    int row;
    int buttonCount;
    ButtonDef buttons[MAX_BUTTONS];
    RECT buttonRects[MAX_BUTTONS];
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
    int hover;
    int pressed;
} App;

static const ButtonDef kMediaButtons[] = {
    {L"esc", A_ESC},
    {L"Fn", A_FN},
    {L"Brightness down", A_BRI_DOWN},
    {L"Brightness up", A_BRI_UP},
    {L"Mute", A_MUTE},
    {L"Volume down", A_VOL_DOWN},
    {L"Volume up", A_VOL_UP},
    {L"Previous", A_PREV},
    {L"Play / pause", A_PLAY},
    {L"Next", A_NEXT}
};

static const wchar_t *const kFunctionLabels[12] = {
    L"F1", L"F2", L"F3", L"F4", L"F5", L"F6",
    L"F7", L"F8", L"F9", L"F10", L"F11", L"F12"
};

static void BuildButtons(App *app) {
    app->buttonCount = 0;
    if (app->row == ROW_MEDIA) {
        for (size_t i = 0; i < sizeof(kMediaButtons) / sizeof(kMediaButtons[0]); i++) {
            app->buttons[app->buttonCount++] = kMediaButtons[i];
        }
        return;
    }
    app->buttons[app->buttonCount++] = (ButtonDef){L"esc", A_ESC};
    app->buttons[app->buttonCount++] = (ButtonDef){L"Fn", A_FN};
    for (int i = 0; i < 12; i++) {
        app->buttons[app->buttonCount++] = (ButtonDef){kFunctionLabels[i], A_F1 + i};
    }
}

static int IconForAction(int action) {
    switch (action) {
        case A_BRI_DOWN: return TBC_ICON_BRIGHTNESS_DOWN;
        case A_BRI_UP: return TBC_ICON_BRIGHTNESS_UP;
        case A_MUTE: return TBC_ICON_MUTE;
        case A_VOL_DOWN: return TBC_ICON_VOLUME_DOWN;
        case A_VOL_UP: return TBC_ICON_VOLUME_UP;
        case A_PREV: return TBC_ICON_PREV;
        case A_PLAY: return TBC_ICON_PLAY;
        case A_NEXT: return TBC_ICON_NEXT;
        default: return TBC_ICON_NONE;
    }
}

static void ComputeLayout(App *app) {
    HMONITOR monitor = MonitorFromPoint((POINT){0, 0}, MONITOR_DEFAULTTOPRIMARY);
    MONITORINFO info;
    info.cbSize = sizeof(info);
    if (!GetMonitorInfoW(monitor, &info)) {
        info.rcMonitor = (RECT){0, 0, GetSystemMetrics(SM_CXSCREEN), GetSystemMetrics(SM_CYSCREEN)};
        info.rcWork = info.rcMonitor;
    }

    int screenWidth = info.rcMonitor.right - info.rcMonitor.left;
    app->contentWidth = (int)llround(screenWidth * (A1990_TOUCHBAR_PX / A1990_SCREEN_PX));
    app->contentHeight = (int)llround(app->contentWidth *
        (A1990_TOUCHBAR_HEIGHT_PX / A1990_TOUCHBAR_PX));
    app->bezel = (int)llround(app->contentWidth * (6.0 / A1990_CALIBRATED_WIDTH_PT));
    app->width = app->contentWidth + app->bezel * 2;
    app->height = app->contentHeight + app->bezel;
    app->cornerRadius = (int)llround(app->contentWidth * (9.0 / A1990_CALIBRATED_WIDTH_PT));
    app->contentX = app->bezel;
    app->contentY = app->bezel;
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
        app->buttonRects[i] = (RECT){x, top, x + buttonWidth, bottom};
        x += buttonWidth + app->gap;
    }
    app->buttonRects[app->buttonCount - 1].right = app->contentX + app->contentWidth;
}

static HRGN CreateTopRoundedRegion(int width, int height, int radius) {
    if (width <= 0 || height <= 0) { return NULL; }
    if (radius > height) { radius = height; }
    if (radius > width / 2) { radius = width / 2; }
    if (radius < 1) {
        return CreateRectRgn(0, 0, width, height);
    }
    const int segments = 16;
    POINT points[64];
    int count = 0;
    for (int i = 0; i <= segments; i++) {
        double t = (M_PI / 2.0) * (double)i / (double)segments;
        points[count++] = (POINT){
            (LONG)llround(radius - radius * cos(t)),
            (LONG)llround(radius - radius * sin(t))
        };
    }
    for (int i = 0; i <= segments; i++) {
        double t = (M_PI / 2.0) * (double)i / (double)segments;
        points[count++] = (POINT){
            (LONG)llround(width - radius + radius * sin(t)),
            (LONG)llround(radius - radius * cos(t))
        };
    }
    points[count++] = (POINT){width, height};
    points[count++] = (POINT){0, height};
    return CreatePolygonRgn(points, count, ALTERNATE);
}

static int HitTest(const App *app, int x, int y) {
    for (int i = 0; i < app->buttonCount; i++) {
        if (PtInRect(&app->buttonRects[i], (POINT){x, y})) { return i; }
    }
    return -1;
}

static void SendVirtualKey(WORD vk) {
    INPUT inputs[2];
    ZeroMemory(inputs, sizeof(inputs));
    inputs[0].type = INPUT_KEYBOARD;
    inputs[0].ki.wVk = vk;
    inputs[1].type = INPUT_KEYBOARD;
    inputs[1].ki.wVk = vk;
    inputs[1].ki.dwFlags = KEYEVENTF_KEYUP;
    SendInput(2, inputs, sizeof(INPUT));
}

static void RunPowerShellHidden(const wchar_t *command) {
    wchar_t powerShell[MAX_PATH];
    UINT length = GetSystemDirectoryW(powerShell, _countof(powerShell));
    if (length == 0 || length >= _countof(powerShell) - 32) { return; }
    wcscat_s(powerShell, _countof(powerShell), L"\\WindowsPowerShell\\v1.0\\powershell.exe");

    wchar_t arguments[4096];
    swprintf_s(arguments, _countof(arguments),
        L"-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -Command \"%ls\"",
        command);

    STARTUPINFOW startup;
    ZeroMemory(&startup, sizeof(startup));
    startup.cb = sizeof(startup);
    startup.dwFlags = STARTF_USESHOWWINDOW;
    startup.wShowWindow = SW_HIDE;
    PROCESS_INFORMATION process;
    ZeroMemory(&process, sizeof(process));
    if (CreateProcessW(powerShell, arguments, NULL, NULL, FALSE, CREATE_NO_WINDOW,
            NULL, NULL, &startup, &process)) {
        CloseHandle(process.hThread);
        CloseHandle(process.hProcess);
    }
}

static void AdjustBrightness(int delta) {
    wchar_t command[2048];
    swprintf_s(command, _countof(command),
        L"$b=(Get-CimInstance -Namespace root/WMI -ClassName WmiMonitorBrightness | "
        L"Select-Object -First 1 -ExpandProperty CurrentBrightness); "
        L"if($null -ne $b){$n=[Math]::Max(0,[Math]::Min(100,[int]$b%+d)); "
        L"Get-CimInstance -Namespace root/WMI -ClassName WmiMonitorBrightnessMethods | "
        L"ForEach-Object { $_.WmiSetBrightness(1,$n) }}",
        delta);
    RunPowerShellHidden(command);
}

static void PerformAction(App *app, int action) {
    if (action == A_FN) {
        app->row = app->row == ROW_MEDIA ? ROW_FUNCTION_KEYS : ROW_MEDIA;
        BuildButtons(app);
        ComputeLayout(app);
        app->hover = -1;
        InvalidateRect(app->hwnd, NULL, TRUE);
        return;
    }
    switch (action) {
        case A_ESC: SendVirtualKey(VK_ESCAPE); break;
        case A_BRI_DOWN: AdjustBrightness(-10); break;
        case A_BRI_UP: AdjustBrightness(10); break;
        case A_MUTE: SendVirtualKey(VK_VOLUME_MUTE); break;
        case A_VOL_DOWN: SendVirtualKey(VK_VOLUME_DOWN); break;
        case A_VOL_UP: SendVirtualKey(VK_VOLUME_UP); break;
        case A_PREV: SendVirtualKey(VK_MEDIA_PREV_TRACK); break;
        case A_PLAY: SendVirtualKey(VK_MEDIA_PLAY_PAUSE); break;
        case A_NEXT: SendVirtualKey(VK_MEDIA_NEXT_TRACK); break;
        default:
            if (action >= A_F1 && action <= A_F12) {
                SendVirtualKey((WORD)(VK_F1 + (action - A_F1)));
            }
            break;
    }
}

static void Paint(App *app) {
    PAINTSTRUCT paint;
    HDC dc = BeginPaint(app->hwnd, &paint);
    RECT client;
    GetClientRect(app->hwnd, &client);
    HDC memory = CreateCompatibleDC(dc);
    HBITMAP bitmap = CreateCompatibleBitmap(dc, client.right, client.bottom);
    HGDIOBJ oldBitmap = SelectObject(memory, bitmap);

    HBRUSH black = CreateSolidBrush(RGB(0, 0, 0));
    FillRect(memory, &client, black);
    DeleteObject(black);

    SetBkMode(memory, TRANSPARENT);
    SetTextColor(memory, RGB(245, 245, 247));
    HGDIOBJ oldFont = SelectObject(memory, app->font);
    HGDIOBJ nullPen = GetStockObject(NULL_PEN);
    HGDIOBJ oldPen = SelectObject(memory, nullPen);

    for (int i = 0; i < app->buttonCount; i++) {
        RECT r = app->buttonRects[i];
        COLORREF color = RGB(30, 30, 32);
        if (app->row == ROW_FUNCTION_KEYS && app->buttons[i].action == A_FN) {
            color = RGB(10, 132, 255);
        }
        if (i == app->hover) { color = RGB(58, 58, 60); }
        if (i == app->pressed) { color = RGB(78, 78, 80); }
        HBRUSH brush = CreateSolidBrush(color);
        HGDIOBJ previousBrush = SelectObject(memory, brush);
        int inset = app->margin > 2 ? 2 : 1;
        int radius = (r.bottom - r.top) / 4;
        RoundRect(memory, r.left + inset, r.top + inset, r.right - inset, r.bottom - inset,
            radius, radius);
        SelectObject(memory, previousBrush);
        DeleteObject(brush);

        int icon = IconForAction(app->buttons[i].action);
        if (icon != TBC_ICON_NONE) {
            int iconSize = (int)llround((r.bottom - r.top - 2 * inset) * 1.06);
            tbc_draw_icon(memory, icon, (r.left + r.right) / 2, (r.top + r.bottom) / 2,
                iconSize, 0xF8F8FA);
        } else {
            wchar_t label[32];
            wcsncpy(label, app->buttons[i].label, 31);
            label[31] = L'\0';
            RECT textRect = r;
            SetTextColor(memory, RGB(245, 245, 247));
            DrawTextW(memory, label, -1, &textRect,
                DT_CENTER | DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX);
        }
    }

    SelectObject(memory, oldPen);
    SelectObject(memory, oldFont);
    BitBlt(dc, 0, 0, client.right, client.bottom, memory, 0, 0, SRCCOPY);
    SelectObject(memory, oldBitmap);
    DeleteObject(bitmap);
    DeleteDC(memory);
    EndPaint(app->hwnd, &paint);
}

static void ShowContextMenu(HWND hwnd) {
    HMENU menu = CreatePopupMenu();
    AppendMenuW(menu, MF_STRING, IDM_EXIT, L"Exit TouchBar Controls");
    POINT point;
    GetCursorPos(&point);
    HWND previousForeground = GetForegroundWindow();
    SetForegroundWindow(hwnd);
    TrackPopupMenu(menu, TPM_RIGHTBUTTON, point.x, point.y, 0, hwnd, NULL);
    if (previousForeground && previousForeground != hwnd && IsWindow(previousForeground)) {
        SetForegroundWindow(previousForeground);
    }
    PostMessageW(hwnd, WM_NULL, 0, 0);
    DestroyMenu(menu);
}

static LRESULT CALLBACK WindowProc(HWND hwnd, UINT message, WPARAM wParam, LPARAM lParam) {
    App *app = (App *)GetWindowLongPtrW(hwnd, GWLP_USERDATA);
    switch (message) {
        case WM_NCCREATE: {
            CREATESTRUCTW *create = (CREATESTRUCTW *)lParam;
            SetWindowLongPtrW(hwnd, GWLP_USERDATA, (LONG_PTR)create->lpCreateParams);
            return DefWindowProcW(hwnd, message, wParam, lParam);
        }
        case WM_MOUSEACTIVATE:
            return MA_NOACTIVATE;
        case WM_ERASEBKGND:
            return 1;
        case WM_PAINT:
            if (app) { Paint(app); }
            return 0;
        case WM_MOUSEMOVE: {
            if (!app) { break; }
            int x = GET_X_LPARAM(lParam);
            int y = GET_Y_LPARAM(lParam);
            int hit = HitTest(app, x, y);
            if (hit != app->hover) {
                app->hover = hit;
                InvalidateRect(hwnd, NULL, FALSE);
            }
            TRACKMOUSEEVENT track = {sizeof(track), TME_LEAVE, hwnd, 0};
            TrackMouseEvent(&track);
            return 0;
        }
        case WM_MOUSELEAVE:
            if (app) { app->hover = -1; InvalidateRect(hwnd, NULL, FALSE); }
            return 0;
        case WM_LBUTTONDOWN: {
            if (!app) { return 0; }
            int hit = HitTest(app, GET_X_LPARAM(lParam), GET_Y_LPARAM(lParam));
            if (hit >= 0) {
                app->pressed = hit;
                SetCapture(hwnd);
                InvalidateRect(hwnd, NULL, FALSE);
            }
            return 0;
        }
        case WM_LBUTTONUP: {
            if (!app) { return 0; }
            int hit = HitTest(app, GET_X_LPARAM(lParam), GET_Y_LPARAM(lParam));
            int pressed = app->pressed;
            app->pressed = -1;
            if (GetCapture() == hwnd) { ReleaseCapture(); }
            if (pressed >= 0 && pressed == hit) {
                PerformAction(app, app->buttons[pressed].action);
            }
            InvalidateRect(hwnd, NULL, FALSE);
            return 0;
        }
        case WM_CAPTURECHANGED:
            if (app) { app->pressed = -1; InvalidateRect(hwnd, NULL, FALSE); }
            return 0;
        case WM_RBUTTONUP:
            if (app) { ShowContextMenu(hwnd); }
            return 0;
        case WM_COMMAND:
            if (LOWORD(wParam) == IDM_EXIT) { DestroyWindow(hwnd); }
            return 0;
        case WM_DESTROY:
            PostQuitMessage(0);
            return 0;
        default:
            break;
    }
    return DefWindowProcW(hwnd, message, wParam, lParam);
}

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE previous, PWSTR commandLine, int showCommand) {
    (void)previous;
    (void)commandLine;
    (void)showCommand;

    HANDLE mutex = CreateMutexW(NULL, TRUE, MUTEX_NAME);
    if (!mutex) { return 1; }
    if (GetLastError() == ERROR_ALREADY_EXISTS) {
        CloseHandle(mutex);
        return 0;
    }

    App app;
    ZeroMemory(&app, sizeof(app));
    app.hover = -1;
    app.pressed = -1;
    app.row = ROW_MEDIA;
    BuildButtons(&app);
    ComputeLayout(&app);

    const wchar_t *className = L"TouchBarControlsWindowClass";
    WNDCLASSEXW cls;
    ZeroMemory(&cls, sizeof(cls));
    cls.cbSize = sizeof(cls);
    cls.lpfnWndProc = WindowProc;
    cls.hInstance = instance;
    cls.hCursor = LoadCursorW(NULL, IDC_ARROW);
    cls.lpszClassName = className;
    if (!RegisterClassExW(&cls)) {
        CloseHandle(mutex);
        return 1;
    }

    int screenWidth = GetSystemMetrics(SM_CXSCREEN);
    app.hwnd = CreateWindowExW(
        WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE,
        className, APP_TITLE, WS_POPUP,
        0, 0, app.width, app.height,
        NULL, NULL, instance, &app);
    if (!app.hwnd) {
        UnregisterClassW(className, instance);
        CloseHandle(mutex);
        return 1;
    }

    int fontHeight = -(int)llround(app.contentHeight * 0.42);
    if (fontHeight > -10) { fontHeight = -10; }
    app.font = CreateFontW(fontHeight, 0, 0, 0, FW_SEMIBOLD, FALSE, FALSE, FALSE,
        DEFAULT_CHARSET, OUT_TT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
        DEFAULT_PITCH | FF_SWISS, L"Segoe UI");

    HRGN region = CreateTopRoundedRegion(app.width, app.height, app.cornerRadius);
    if (region) {
        if (!SetWindowRgn(app.hwnd, region, TRUE)) { DeleteObject(region); }
    }

    HMONITOR monitor = MonitorFromPoint((POINT){0, 0}, MONITOR_DEFAULTTOPRIMARY);
    MONITORINFO info;
    info.cbSize = sizeof(info);
    RECT work = {0, 0, GetSystemMetrics(SM_CXSCREEN), GetSystemMetrics(SM_CYSCREEN)};
    RECT bounds = work;
    if (GetMonitorInfoW(monitor, &info)) {
        work = info.rcWork;
        bounds = info.rcMonitor;
        screenWidth = bounds.right - bounds.left;
    }
    int x = bounds.left + (screenWidth - app.width) / 2;
    int y = work.bottom - app.height;
    SetWindowPos(app.hwnd, HWND_TOPMOST, x, y, app.width, app.height,
        SWP_NOACTIVATE | SWP_SHOWWINDOW);

    MSG message;
    while (GetMessageW(&message, NULL, 0, 0) > 0) {
        TranslateMessage(&message);
        DispatchMessageW(&message);
    }

    if (app.font) { DeleteObject(app.font); }
    if (app.hwnd) { DestroyWindow(app.hwnd); }
    UnregisterClassW(className, instance);
    CloseHandle(mutex);
    return 0;
}
