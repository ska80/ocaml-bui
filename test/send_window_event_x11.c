/* Resize a named X11 test window or send it close and focus events. */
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

static int parse_dimension(const char *text, unsigned int *dimension)
{
  char *end;
  const long pixels = strtol(text, &end, 10);
  if (end == text || *end || pixels < 1 || pixels > 4096) {
    return 0;
  }
  *dimension = (unsigned int)pixels;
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
  unsigned int width = 0, height = 0;
  if (resize) {
    if (argc != 5 || !parse_dimension(argv[3], &width) || !parse_dimension(argv[4], &height)) {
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
    sent = resize_window(display, window, width, height);
  } else {
    sent = close_request ? send_close(display, window) : send_focus_cycle(display, window);
  }
  XSync(display, False);
  XCloseDisplay(display);
  return sent ? 0 : 5;
}
