/* Send X11 close and focus events to a named test window. */
#include <X11/Xlib.h>
#include <stdio.h>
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

int main(int argc, char **argv)
{
  if (argc != 3 || (strcmp(argv[1], "close") && strcmp(argv[1], "focus-cycle"))) {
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

  const int sent = strcmp(argv[1], "close") == 0
                     ? send_close(display, window)
                     : send_focus_cycle(display, window);
  XSync(display, False);
  XCloseDisplay(display);
  return sent ? 0 : 5;
}
