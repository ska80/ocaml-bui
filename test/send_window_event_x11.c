/* Send input to a named X11 test window or act as its clipboard peer. */
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int ignore_x_error(Display* display, XErrorEvent* error) {
    (void)display;
    (void)error;
    return 0;
}

static Window find_window(Display* display, Window window, const char* title) {
    char* name  = NULL;
    int   match = 0;
    if (XFetchName(display, window, &name) && name) {
        match = strcmp(name, title) == 0;
        XFree(name);
    }
    Window       root, parent, *children = NULL;
    unsigned int count;
    if (!XQueryTree(display, window, &root, &parent, &children, &count)) {
        return None;
    }
    Window found = None;
    for (unsigned int i = 0; i < count && found == None; ++i) {
        found = find_window(display, children[i], title);
    }
    if (children) {
        XFree(children);
    }
    /* A window manager can copy the title onto its frame. Prefer the
       client inside that frame so synthetic input reaches BUI. */
    return found != None ? found : (match ? window : None);
}

static int send_close(Display* display, Window window) {
    XEvent event               = {0};
    event.xclient.type         = ClientMessage;
    event.xclient.display      = display;
    event.xclient.window       = window;
    event.xclient.message_type = XInternAtom(display, "WM_PROTOCOLS", False);
    event.xclient.format       = 32;
    event.xclient.data.l[0]    = (long)XInternAtom(display, "WM_DELETE_WINDOW", False);
    event.xclient.data.l[1]    = CurrentTime;
    return XSendEvent(display, window, False, NoEventMask, &event);
}

static int send_focus_cycle(Display* display, Window window) {
    const int types[] = {FocusIn, FocusIn, FocusOut, FocusOut, FocusIn};
    for (size_t i = 0; i < sizeof(types) / sizeof(types[0]); ++i) {
        XEvent event         = {0};
        event.xfocus.type    = types[i];
        event.xfocus.display = display;
        event.xfocus.window  = window;
        event.xfocus.mode    = NotifyNormal;
        event.xfocus.detail  = NotifyNonlinear;
        if (!XSendEvent(display, window, False, FocusChangeMask, &event)) {
            return 0;
        }
    }
    return 1;
}

static int send_click(Display* display, Window window, unsigned int x, unsigned int y,
                      unsigned int modifiers) {
    XEvent event              = {0};
    event.xbutton.type        = ButtonPress;
    event.xbutton.display     = display;
    event.xbutton.window      = window;
    event.xbutton.root        = DefaultRootWindow(display);
    event.xbutton.x           = (int)x;
    event.xbutton.y           = (int)y;
    event.xbutton.button      = Button1;
    event.xbutton.state       = modifiers;
    event.xbutton.same_screen = True;
    if (!XSendEvent(display, window, False, ButtonPressMask, &event)) {
        return 0;
    }
    event.xbutton.type  = ButtonRelease;
    event.xbutton.state = modifiers | Button1Mask;
    return XSendEvent(display, window, False, ButtonReleaseMask, &event);
}

static int wait_until_viewable(Display* display, Window window) {
    for (int attempt = 0; attempt < 100; ++attempt) {
        XWindowAttributes attributes;
        if (XGetWindowAttributes(display, window, &attributes) &&
            attributes.map_state == IsViewable) {
            return 1;
        }
        poll(NULL, 0, 20);
    }
    fprintf(stderr, "The X11 test window did not become viewable.\n");
    return 0;
}

static int send_key(Display* display, Window window, KeySym symbol, unsigned int modifiers) {
    const KeyCode keycode = XKeysymToKeycode(display, symbol);
    if (!keycode) {
        fprintf(stderr, "The X11 keymap has no keycode for the requested key.\n");
        return 0;
    }
    XEvent event       = {0};
    event.xkey.type    = KeyPress;
    event.xkey.display = display;
    event.xkey.window  = window;
    event.xkey.root    = DefaultRootWindow(display);
    event.xkey.keycode = keycode;
    event.xkey.state   = ((modifiers & 1) ? ControlMask : 0) | ((modifiers & 2) ? ShiftMask : 0) |
                       ((modifiers & 4) ? Mod1Mask : 0);
    event.xkey.same_screen = True;
    if (!XSendEvent(display, window, False, KeyPressMask, &event)) {
        return 0;
    }
    event.xkey.type = KeyRelease;
    return XSendEvent(display, window, False, KeyReleaseMask, &event);
}

static int wait_for_selection(Display* display, Window window, int type, XEvent* event) {
    for (int attempt = 0; attempt < 1000; ++attempt) {
        if (XCheckTypedWindowEvent(display, window, type, event)) return 1;
        poll(NULL, 0, 2);
    }
    fprintf(stderr, "The X11 clipboard peer did not receive event %d.\n", type);
    return 0;
}

static int read_clipboard(Display* display, Window peer, Atom clipboard, Atom utf8,
                          const char* expected) {
    const Atom property = XInternAtom(display, "BUI_TEST_CLIPBOARD", False);
    XConvertSelection(display, clipboard, utf8, property, peer, CurrentTime);
    XFlush(display);
    XEvent event;
    if (!wait_for_selection(display, peer, SelectionNotify, &event) ||
        event.xselection.property != property)
        return 0;

    const size_t   length = strlen(expected);
    Atom           actual_type;
    int            format;
    unsigned long  count, remainder;
    unsigned char* bytes = NULL;
    const int status  = XGetWindowProperty(display, peer, property, 0, (long)(length / 4 + 1), True,
                                           utf8, &actual_type, &format, &count, &remainder, &bytes);
    const int matches = status == Success && actual_type == utf8 && format == 8 &&
                        count == length && remainder == 0 &&
                        (length == 0 || (bytes && memcmp(bytes, expected, length) == 0));
    if (bytes) XFree(bytes);
    return matches;
}

static int exchange_clipboard(Display* display, Window window, const char* expected,
                              const char* offer) {
    const Atom   clipboard = XInternAtom(display, "CLIPBOARD", False);
    const Atom   utf8      = XInternAtom(display, "UTF8_STRING", False);
    const Window peer =
        XCreateSimpleWindow(display, DefaultRootWindow(display), 0, 0, 1, 1, 0, 0, 0);
    if (XGetSelectionOwner(display, clipboard) != window ||
        !read_clipboard(display, peer, clipboard, utf8, expected)) {
        fprintf(stderr, "The X11 clipboard peer did not receive the expected text.\n");
        return 0;
    }

    XSetSelectionOwner(display, clipboard, peer, CurrentTime);
    if (XGetSelectionOwner(display, clipboard) != peer ||
        !send_key(display, window, XStringToKeysym("F5"), 0))
        return 0;
    XFlush(display);
    XEvent event;
    if (!wait_for_selection(display, peer, SelectionRequest, &event)) return 0;
    const XSelectionRequestEvent* request = &event.xselectionrequest;
    if (request->requestor != window || request->selection != clipboard ||
        request->target != utf8 || request->property == None)
        return 0;

    XChangeProperty(display, window, request->property, utf8, 8, PropModeReplace,
                    (const unsigned char*)offer, (int)strlen(offer));
    XEvent reply               = {0};
    reply.xselection.type      = SelectionNotify;
    reply.xselection.display   = display;
    reply.xselection.requestor = window;
    reply.xselection.selection = clipboard;
    reply.xselection.target    = utf8;
    reply.xselection.property  = request->property;
    reply.xselection.time      = request->time;
    return XSendEvent(display, window, False, NoEventMask, &reply);
}

static int send_move(Display* display, Window window, int x, int y) {
    XEvent event              = {0};
    event.xmotion.type        = MotionNotify;
    event.xmotion.display     = display;
    event.xmotion.window      = window;
    event.xmotion.root        = DefaultRootWindow(display);
    event.xmotion.x           = x;
    event.xmotion.y           = y;
    event.xmotion.same_screen = True;
    const int sent            = XSendEvent(display, window, False, PointerMotionMask, &event);
    XSync(display, False);
    return sent;
}

static int tooltip_pixel(Display* display, Window window, unsigned long* pixel) {
    /* Below the button, where the tooltip appears in the test view. */
    XImage* image = XGetImage(display, window, 20, 38, 1, 1, AllPlanes, ZPixmap);
    if (!image) {
        return 0;
    }
    *pixel = XGetPixel(image, 0, 0);
    XDestroyImage(image);
    return 1;
}

static int wait_for_tooltip(Display* display, Window window, unsigned long background,
                            int visible) {
    for (int attempt = 0; attempt < 100; ++attempt) {
        unsigned long pixel;
        if (!tooltip_pixel(display, window, &pixel)) {
            return 0;
        }
        if ((pixel != background) == visible) {
            return 1;
        }
        poll(NULL, 0, 20);
    }
    fprintf(stderr, "The tooltip did not %s.\n", visible ? "appear" : "clear");
    return 0;
}

static int check_tooltip(Display* display, Window window) {
    unsigned long background;
    return tooltip_pixel(display, window, &background) && send_move(display, window, 12, 10) &&
           wait_for_tooltip(display, window, background, 1) &&
           send_move(display, window, 300, 85) && wait_for_tooltip(display, window, background, 0);
}

static int parse_number(const char* text, int minimum, unsigned int* number) {
    char*      end;
    const long pixels = strtol(text, &end, 10);
    if (end == text || *end || pixels < minimum || pixels > 4096) {
        return 0;
    }
    *number = (unsigned int)pixels;
    return 1;
}

static int resize_window(Display* display, Window window, unsigned int width, unsigned int height) {
    XResizeWindow(display, window, width, height);
    XWindowAttributes attributes;
    /* Query the server so the resize is complete before the test continues. */
    if (XGetWindowAttributes(display, window, &attributes) && attributes.width == (int)width &&
        attributes.height == (int)height) {
        return 1;
    }
    fprintf(stderr, "Test window did not resize to %ux%u. Use X11 without a window manager.\n",
            width, height);
    return 0;
}

int main(int argc, char** argv) {
    if (argc < 3) {
        return 2;
    }
    const int    close_request = strcmp(argv[1], "close") == 0;
    const int    resize        = strcmp(argv[1], "resize") == 0;
    const int    ctrl_click    = strcmp(argv[1], "ctrl-click") == 0;
    const int    click         = ctrl_click || strcmp(argv[1], "click") == 0;
    const int    tooltip       = strcmp(argv[1], "tooltip-cycle") == 0;
    const int    key           = strcmp(argv[1], "key") == 0;
    const int    clipboard     = strcmp(argv[1], "clipboard-exchange") == 0;
    KeySym       symbol        = NoSymbol;
    unsigned int first = 0, second = 0;
    if (clipboard) {
        if (argc != 5) return 2;
    } else if (key) {
        if (argc != 5 || (symbol = XStringToKeysym(argv[3])) == NoSymbol ||
            !parse_number(argv[4], 0, &first) || first > 7) {
            return 2;
        }
    } else if (resize || click) {
        const int minimum = resize ? 1 : 0;
        if (argc != 5 || !parse_number(argv[3], minimum, &first) ||
            !parse_number(argv[4], minimum, &second)) {
            return 2;
        }
    } else if (argc != 3 || (!close_request && !tooltip && strcmp(argv[1], "focus-cycle"))) {
        return 2;
    }
    Display* display = XOpenDisplay(NULL);
    if (!display) {
        return 3;
    }

    /* A window can go away while we traverse the manager's tree. */
    XSetErrorHandler(ignore_x_error);
    const Window window = find_window(display, DefaultRootWindow(display), argv[2]);
    if (window == None) {
        fprintf(stderr, "Test window not found: %s\n", argv[2]);
        XCloseDisplay(display);
        return 4;
    }

    if ((key || click || clipboard) && !wait_until_viewable(display, window)) {
        XCloseDisplay(display);
        return 5;
    }

    int sent;
    if (resize) {
        sent = resize_window(display, window, first, second);
    } else if (click) {
        sent = send_click(display, window, first, second, ctrl_click ? ControlMask : 0);
    } else if (key) {
        sent = send_key(display, window, symbol, first);
    } else if (clipboard) {
        sent = exchange_clipboard(display, window, argv[3], argv[4]);
    } else if (tooltip) {
        sent = check_tooltip(display, window);
    } else {
        sent = close_request ? send_close(display, window) : send_focus_cycle(display, window);
    }
    XSync(display, False);
    XCloseDisplay(display);
    return sent ? 0 : 5;
}
