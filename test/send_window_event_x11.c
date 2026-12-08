/* Resize a named X11 test window or send it input and window events. */
#include <X11/Xlib.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int ignore_x_error(Display *display, XErrorEvent *error)
{
  (void)display;
  (void)error;
  return 0;
}

static Window find_window(Display *display, Window window, const char *title)
{
  char *name = NULL;
  if (XFetchName(display, window, &name) && name) {
    const int match = strcmp(name, title) == 0;
    XFree(name);
    if (match) {
      return window;
    }
  }
  Window root, parent, *children = NULL;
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
  return found;
}

static int send_close(Display *display, Window window)
{
  XEvent event = {0};
  event.xclient.type = ClientMessage;
  event.xclient.display = display;
  event.xclient.window = window;
  event.xclient.message_type = XInternAtom(display, "WM_PROTOCOLS", False);
  event.xclient.format = 32;
  event.xclient.data.l[0] = (long)XInternAtom(display, "WM_DELETE_WINDOW", False);
  event.xclient.data.l[1] = CurrentTime;
  return XSendEvent(display, window, False, NoEventMask, &event);
}

static int send_focus_cycle(Display *display, Window window)
{
  const int types[] = {FocusIn, FocusIn, FocusOut, FocusOut, FocusIn};
  for (size_t i = 0; i < sizeof(types) / sizeof(types[0]); ++i) {
    XEvent event = {0};
    event.xfocus.type = types[i];
    event.xfocus.display = display;
    event.xfocus.window = window;
    event.xfocus.mode = NotifyNormal;
    event.xfocus.detail = NotifyNonlinear;
    if (!XSendEvent(display, window, False, FocusChangeMask, &event)) {
      return 0;
    }
  }
  return 1;
}

static int send_click(Display *display, Window window, unsigned int x, unsigned int y)
{
  XEvent event = {0};
  event.xbutton.type = ButtonPress;
  event.xbutton.display = display;
  event.xbutton.window = window;
  event.xbutton.root = DefaultRootWindow(display);
  event.xbutton.x = (int)x;
  event.xbutton.y = (int)y;
  event.xbutton.button = Button1;
  event.xbutton.same_screen = True;
  if (!XSendEvent(display, window, False, ButtonPressMask, &event)) {
    return 0;
  }
  event.xbutton.type = ButtonRelease;
  event.xbutton.state = Button1Mask;
  return XSendEvent(display, window, False, ButtonReleaseMask, &event);
}

static int parse_number(const char *text, int minimum, unsigned int *number)
{
  char *end;
  const long pixels = strtol(text, &end, 10);
  if (end == text || *end || pixels < minimum || pixels > 4096) {
    return 0;
  }
  *number = (unsigned int)pixels;
  return 1;
}

static int resize_window(Display *display, Window window, unsigned int width, unsigned int height)
{
  XResizeWindow(display, window, width, height);
  XWindowAttributes attributes;
  /* Query the server so the resize is complete before the test continues. */
  if (XGetWindowAttributes(display, window, &attributes) &&
      attributes.width == (int)width && attributes.height == (int)height) {
    return 1;
  }
  fprintf(stderr, "Test window did not resize to %ux%u. Use X11 without a window manager.\n",
          width, height);
  return 0;
}

int main(int argc, char **argv)
{
  if (argc < 3) {
    return 2;
  }
  const int close_request = strcmp(argv[1], "close") == 0;
  const int resize = strcmp(argv[1], "resize") == 0;
  const int click = strcmp(argv[1], "click") == 0;
  unsigned int first = 0, second = 0;
  if (resize || click) {
    const int minimum = resize ? 1 : 0;
    if (argc != 5 || !parse_number(argv[3], minimum, &first) ||
        !parse_number(argv[4], minimum, &second)) {
      return 2;
    }
  } else if (argc != 3 || (!close_request && strcmp(argv[1], "focus-cycle"))) {
    return 2;
  }
  Display *display = XOpenDisplay(NULL);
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

  int sent;
  if (resize) {
    sent = resize_window(display, window, first, second);
  } else if (click) {
    sent = send_click(display, window, first, second);
  } else {
    sent = close_request ? send_close(display, window) : send_focus_cycle(display, window);
  }
  XSync(display, False);
  XCloseDisplay(display);
  return sent ? 0 : 5;
}
