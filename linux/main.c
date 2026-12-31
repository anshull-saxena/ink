// Ink for X11. All UI, focus and keyboard work stays on the GTK thread.
#include "../ink.h"
#include <X11/XKBlib.h>
#include <X11/extensions/XInput2.h>
#include <X11/extensions/XTest.h>
#include <gdk/gdkx.h>
#include <gtk/gtk.h>
#include <math.h>
#include <fcntl.h>
#include <pulse/simple.h>
#include <sys/file.h>
#include <unistd.h>

static GtkWidget *panel;
static Display *display;
static Window target;
static int xi;
static int active, finishing, stop;
static InkBar edge;
static guint tick_id;
static gint64 last_frame;
static uint8_t level;
static int token;
// Which pack is in use. Words typed or clicks made since the last paste.
static int lang;
static bool typed = true, typed_before = true;
static Window last_target;
static void show(const char *s);
static bool change(int to);
#include "guide.h"
static guint timeout;
static const char *message;
static bool canceled, failed;
static char *text;

static const char *langs[] = {"en", "hi"};
static const char *hash[] = {
    "78ab8bfdf294829dcc804ec9403283bb9ce4e69483ea59812c49ea5934b7ee69",
    "8b936c34c4aa1857425c016e5e304db87419129d3509835fd539ade5ddd4a133"};
static char *installed(void) {
  return g_build_filename(g_get_user_data_dir(), "in.cleanseal.ink",
                          "speech.tzf", NULL);
}
// The language of a pack, or -1 if it's missing or damaged.
static int identify(const char *file) {
  g_autoptr(GMappedFile) mapped = g_mapped_file_new(file, FALSE, NULL);
  if (!mapped)
    return -1;
  g_autofree char *digest = g_compute_checksum_for_data(
      G_CHECKSUM_SHA256, (const guchar *)g_mapped_file_get_contents(mapped),
      g_mapped_file_get_length(mapped));
  return !strcmp(digest, hash[0]) ? 0 : !strcmp(digest, hash[1]) ? 1 : -1;
}
// Check the installer's pack, load it, then put it in place of the installed one.
static bool change(int to) {
  g_autofree char *binary = g_file_read_link("/proc/self/exe", NULL);
  g_autofree char *file = installed();
  g_autofree char *folder = g_path_get_dirname(file);
  if (!binary || g_mkdir_with_parents(folder, 0700))
    return false;
  g_autofree char *dir = g_path_get_dirname(binary);
  g_autofree char *source =
      g_build_filename(dir, "Setup", to ? "hi.tzf" : "en.tzf", NULL);
  if (identify(source) != to || !ink_load(source, langs[to]))
    return false;
  g_autoptr(GMappedFile) mapped = g_mapped_file_new(source, FALSE, NULL);
  if (!mapped || !g_file_set_contents_full(
                     file, g_mapped_file_get_contents(mapped),
                     g_mapped_file_get_length(mapped),
                     G_FILE_SET_CONTENTS_CONSISTENT, 0600, NULL)) {
    ink_load(file, langs[lang]);
    return false;
  }
  lang = to;
  return true;
}
static bool setup(void) {
  g_autofree char *file = installed();
  int found = identify(file);
  if (found >= 0 && ink_load(file, langs[found])) {
    lang = found;
    return true;
  }
  if (!guide_page(true))
    exit(0);
  GtkWidget *dialog = gtk_message_dialog_new(
      NULL, GTK_DIALOG_MODAL, GTK_MESSAGE_QUESTION, GTK_BUTTONS_NONE,
      "Which language will you dictate in?");
  gtk_window_set_title(GTK_WINDOW(dialog), "Ink by Cleanseal");
  gtk_message_dialog_format_secondary_text(
      GTK_MESSAGE_DIALOG(dialog),
      "You can change it any time from Ink’s menu. Ink works offline and can’t "
      "switch languages mid-sentence.\n\nComing soon: hinglish-tiny-tdt\nOur "
      "open-source model for switching between English and Hindi in one "
      "sentence, with Romanized output. Offline CPU targets: up to 15 MiB on "
      "disk and under 300 ms to partial text (p95).");
  gtk_dialog_add_buttons(GTK_DIALOG(dialog), "English", 0, "हिन्दी (Hindi)", 1,
                         NULL);
  int choice = gtk_dialog_run(GTK_DIALOG(dialog));
  gtk_widget_destroy(dialog);
  if (choice < 0)
    exit(0);
  if (!change(choice))
    return false;
  guide_page(false);
  return true;
}
// Ink is started from an icon, where nobody sees the terminal.
static int refuse(const char *what, const char *why) {
  GtkWidget *dialog = gtk_message_dialog_new(NULL, GTK_DIALOG_MODAL,
                                             GTK_MESSAGE_ERROR,
                                             GTK_BUTTONS_CLOSE, "%s", what);
  gtk_window_set_title(GTK_WINDOW(dialog), "Ink by Cleanseal");
  gtk_message_dialog_format_secondary_text(GTK_MESSAGE_DIALOG(dialog), "%s",
                                           why);
  g_printerr("Ink: %s %s\n", what, why);
  gtk_dialog_run(GTK_DIALOG(dialog));
  gtk_widget_destroy(dialog);
  return 1;
}
// Two copies would both type.
static bool alone(void) {
  g_autofree char *path =
      g_build_filename(g_get_user_runtime_dir(), "in.cleanseal.ink.lock", NULL);
  int lock = open(path, O_CREAT | O_RDWR | O_CLOEXEC, 0600);
  return lock < 0 || !flock(lock, LOCK_EX | LOCK_NB);
}
static void redraw(void) {
  int w = message ? MAX(154, (int)strlen(message) * 8 + 24) : 10;
  GdkMonitor *mon = gdk_display_get_primary_monitor(gdk_display_get_default());
  if (!mon)
    mon = gdk_display_get_monitor(gdk_display_get_default(), 0);
  GdkRectangle r;
  gdk_monitor_get_workarea(mon, &r);
  int h = message ? 44 : 78;
  if (!active || finishing) {
    if (tick_id)
      gtk_widget_remove_tick_callback(panel, tick_id);
    tick_id = 0;
    level = 0;
  }
  edge = ink_bar(edge, ink_mode(), level, 0);
  gtk_window_resize(GTK_WINDOW(panel), w, h);
  gtk_window_move(GTK_WINDOW(panel), r.x + r.width - w,
                  r.y + r.height - 92 - h / 2);
  gtk_widget_queue_draw(panel);
}
static gboolean clear_message(gpointer arg) {
  timeout = 0;
  message = NULL;
  redraw();
  return G_SOURCE_REMOVE;
}
static void show(const char *s) {
  if (timeout)
    g_source_remove(timeout);
  message = s;
  timeout = s ? g_timeout_add(2300, clear_message, NULL) : 0;
  redraw();
}
static void bar(cairo_t *c, double x, double y, double h, double w) {
  cairo_set_line_width(c, w);
  cairo_move_to(c, x, y - (h - w) / 2);
  cairo_line_to(c, x, y + (h - w) / 2);
  cairo_stroke(c);
}
static gboolean draw(GtkWidget *widget, cairo_t *c, gpointer arg) {
  double w = gtk_widget_get_allocated_width(widget);
  cairo_set_operator(c, CAIRO_OPERATOR_SOURCE);
  cairo_set_source_rgba(c, 0, 0, 0, 0);
  cairo_paint(c);
  if (!message) {
    double len = edge.length;
    // X11 without a compositor draws transparent areas black. Clip to the
    // actual stroke.
    if (!gtk_widget_is_composited(widget)) {
      cairo_rectangle_int_t r = {(int)(w - 3 - edge.width / 2),
                                 (int)(39 - len / 2), (int)ceil(edge.width),
                                 (int)ceil(len)};
      cairo_region_t *region = cairo_region_create_rectangle(&r);
      gtk_widget_shape_combine_region(widget, region);
      cairo_region_destroy(region);
    }
    cairo_set_line_cap(c, CAIRO_LINE_CAP_ROUND);
    if (active)
      cairo_set_source_rgb(c, 1, 75. / 255, 19. / 255);
    else
      cairo_set_source_rgba(c, .45, .46, .49,
                            gtk_widget_is_composited(widget) ? edge.opacity
                                                             : 1);
    bar(c, w - 3, 39, len, edge.width);
    return TRUE;
  }
  if (!gtk_widget_is_composited(widget)) gtk_widget_shape_combine_region(widget, NULL);
  cairo_set_source_rgb(c, 11. / 255, 12. / 255, 14. / 255);
  cairo_arc(c, 7, 7, 7, M_PI, 1.5 * M_PI);
  cairo_arc(c, w - 7, 7, 7, 1.5 * M_PI, 2 * M_PI);
  cairo_arc(c, w - 7, 37, 7, 0, M_PI / 2);
  cairo_arc(c, 7, 37, 7, M_PI / 2, M_PI);
  cairo_fill(c);
  cairo_set_line_cap(c, CAIRO_LINE_CAP_ROUND);
  cairo_set_source_rgb(c, 1, 1, 1);
  if (message) {
    cairo_move_to(c, 12, 26);
    cairo_select_font_face(c, "monospace", 0, 0);
    cairo_set_font_size(c, 12);
    cairo_show_text(c, message);
  }
  return TRUE;
}
static Window focused(void) {
  Window w;
  int revert;
  XGetInputFocus(display, &w, &revert);
  return w;
}
static unsigned modifiers(void) {
  Window a, b;
  int x, y, z, t;
  unsigned state = 0;
  XQueryPointer(display, DefaultRootWindow(display), &a, &b, &x, &y, &z, &t,
                &state);
  return state & (ShiftMask | ControlMask | Mod1Mask | Mod4Mask);
}
// What was on the clipboard, in every format it was offered in.
typedef struct {
  GArray *types;     // GtkTargetEntry
  GPtrArray *values; // GtkSelectionData
} Saved;
static Saved *previous;
static guint restore_timer;
static bool supplied;
static void forget(Saved *s) {
  if (!s)
    return;
  for (guint i = 0; i < s->types->len; i++)
    g_free(g_array_index(s->types, GtkTargetEntry, i).target);
  g_array_free(s->types, TRUE);
  g_ptr_array_free(s->values, TRUE);
  g_free(s);
}
static Saved *save(GtkClipboard *cb) {
  GdkAtom *formats = NULL;
  int n = 0;
  if (!gtk_clipboard_wait_for_targets(cb, &formats, &n))
    return NULL;
  Saved *s = g_new0(Saved, 1);
  s->types = g_array_new(FALSE, FALSE, sizeof(GtkTargetEntry));
  s->values =
      g_ptr_array_new_with_free_func((GDestroyNotify)gtk_selection_data_free);
  for (int i = 0; i < n; i++) {
    char *name = gdk_atom_name(formats[i]);
    // Requests to the owner, not contents.
    GtkSelectionData *data =
        g_str_equal(name, "TARGETS") || g_str_equal(name, "MULTIPLE") ||
                g_str_equal(name, "TIMESTAMP") ||
                g_str_equal(name, "SAVE_TARGETS") || g_str_equal(name, "DELETE")
            ? NULL
            : gtk_clipboard_wait_for_contents(cb, formats[i]);
    if (data && gtk_selection_data_get_length(data) >= 0) {
      GtkTargetEntry entry = {name, 0, s->values->len};
      g_array_append_val(s->types, entry);
      g_ptr_array_add(s->values, data);
    } else {
      if (data)
        gtk_selection_data_free(data);
      g_free(name);
    }
  }
  g_free(formats);
  if (!s->values->len)
    g_clear_pointer(&s, forget);
  return s;
}
static void give_back(GtkClipboard *cb, GtkSelectionData *data, guint info,
                      gpointer arg) {
  GtkSelectionData *old = g_ptr_array_index(((Saved *)arg)->values, info);
  gtk_selection_data_set(data, gtk_selection_data_get_data_type(old),
                         gtk_selection_data_get_format(old),
                         gtk_selection_data_get_data(old),
                         gtk_selection_data_get_length(old));
}
static void given_up(GtkClipboard *cb, gpointer arg) { forget(arg); }
static void supply(GtkClipboard *cb, GtkSelectionData *data, guint info,
                   gpointer text) {
  supplied = true;
  gtk_selection_data_set_text(data, text, -1);
}
static void lost(GtkClipboard *cb, gpointer data) {
  g_free(data);
  token = 0;
  g_clear_pointer(&previous, forget);
  if (restore_timer) {
    g_source_remove(restore_timer);
    restore_timer = 0;
  }
}
// Words that couldn't be typed are never thrown away.
static void keep(const char *words) {
  gtk_clipboard_set_text(gtk_clipboard_get(GDK_SELECTION_CLIPBOARD), words, -1);
  last_target = 0;
  show("Copied. Press Ctrl+V");
}
static gboolean restore(gpointer words) {
  restore_timer = 0;
  if (!token)
    return G_SOURCE_REMOVE;
  GtkClipboard *cb = gtk_clipboard_get(GDK_SELECTION_CLIPBOARD);
  if (!supplied) {
    keep(words);
    return G_SOURCE_REMOVE;
  }
  Saved *old = g_steal_pointer(&previous);
  if (!old)
    gtk_clipboard_clear(cb);
  else if (!gtk_clipboard_set_with_data(
               cb, (GtkTargetEntry *)old->types->data, old->types->len,
               give_back, given_up, old))
    forget(old);
  return G_SOURCE_REMOVE;
}
static gboolean typing(gpointer arg);
static bool paste(void) {
  GtkClipboard *cb = gtk_clipboard_get(GDK_SELECTION_CLIPBOARD);
  if (token)
    return false;
  previous = save(cb);
  if (canceled || focused() != target || modifiers()) {
    g_clear_pointer(&previous, forget);
    return false;
  }
  GtkTargetEntry types[] = {{"UTF8_STRING", 0, 0},
                            {"text/plain;charset=utf-8", 0, 0},
                            {"text/plain", 0, 0},
                            {"STRING", 0, 0},
                            {"TEXT", 0, 0}};
  // Two dictations in a row need a space between them.
  bool space = last_target == target && !typed && !strchr(",.!?;:)", *text);
  char *transcript = g_strconcat(space ? " " : "", text, NULL);
  supplied = false;
  if (!gtk_clipboard_set_with_data(cb, types, G_N_ELEMENTS(types), supply, lost,
                                   transcript)) {
    g_free(transcript);
    g_clear_pointer(&previous, forget);
    return false;
  }
  token = 1;
  restore_timer = g_timeout_add_full(G_PRIORITY_DEFAULT, 650, restore,
                                     g_strdup(text), g_free);
  KeyCode ctrl = XKeysymToKeycode(display, XK_Control_L),
          v = XKeysymToKeycode(display, XK_v);
  if (!ctrl || !v || focused() != target)
    return false;
  XTestFakeKeyEvent(display, ctrl, True, 0);
  XTestFakeKeyEvent(display, v, True, 0);
  XTestFakeKeyEvent(display, v, False, 0);
  XTestFakeKeyEvent(display, ctrl, False, 0);
  XFlush(display);
  last_target = target;
  g_timeout_add(100, typing, NULL);
  return true;
}
static gboolean insert(gpointer arg) {
  static int waits;
  if (!canceled && modifiers() && ++waits < 75)
    return G_SOURCE_CONTINUE;
  waits = 0;
  const char *error = NULL;
  if (canceled)
    ;
  else if (!text || !*text)
    error = failed ? "Microphone unavailable" : "No speech heard";
  else if (focused() != target || modifiers() || !paste())
    keep(text), error = message;
  else if (failed)
    error = "Microphone disconnected";
  ink_free(text);
  text = NULL;
  active = finishing = 0;
  ink_event(INK_RESET);
  show(error);
  return G_SOURCE_REMOVE;
}
static gboolean typing(gpointer arg) {
  typed = false;
  return G_SOURCE_REMOVE;
}
static gboolean complete(gpointer arg) {
  finishing = 1;
  redraw();
  g_timeout_add(10, insert, NULL);
  return G_SOURCE_REMOVE;
}
static gboolean animate(GtkWidget *widget, GdkFrameClock *clock, gpointer arg) {
  gint64 now = gdk_frame_clock_get_frame_time(clock);
  double previous = edge.length;
  if (now <= last_frame)
    return G_SOURCE_CONTINUE;
  edge = ink_bar(edge, ink_mode(), level, (now - last_frame) / 1e6);
  last_frame = now;
  gtk_widget_queue_draw(panel);
  if (previous != edge.length)
    return G_SOURCE_CONTINUE;
  tick_id = 0;
  return G_SOURCE_REMOVE;
}
static gboolean meter(gpointer arg) {
  if (active && !finishing) {
    level = GPOINTER_TO_UINT(arg);
    if (!tick_id) {
      last_frame = g_get_monotonic_time();
      tick_id = gtk_widget_add_tick_callback(panel, animate, NULL, NULL);
    }
  }
  return G_SOURCE_REMOVE;
}
static gpointer capture(gpointer unused) {
  pa_sample_spec spec = {PA_SAMPLE_FLOAT32NE, 16000, 1};
  pa_buffer_attr attr = {.maxlength = (uint32_t)-1, .fragsize = 1280};
  pa_simple *mic = pa_simple_new(NULL, "Ink", PA_STREAM_RECORD, NULL,
                                 "Dictation", &spec, NULL, &attr, NULL);
  void *session = mic ? ink_start() : NULL;
  bool bad = !session;
  G_STATIC_ASSERT(sizeof(uintptr_t) == 8);
  float pcm[320];
  while (!bad && !g_atomic_int_get(&stop)) {
    if (pa_simple_read(mic, pcm, sizeof pcm, NULL) < 0) {
      bad = true;
      break;
    }
    int bars = ink_level(session, pcm, 320);
    if (bars >= 0)
      g_idle_add(meter, (gpointer)(uintptr_t)bars);
    ink_push(session, pcm, 320);
  }
  if (mic)
    pa_simple_free(mic);
  failed = bad;
  text = ink_stop(session, g_atomic_int_get(&stop) == 2);
  g_idle_add(complete, NULL);
  return NULL;
}
static void input(int e) {
  if (finishing && e != INK_ESCAPE)
    return;
  if (e == INK_ESCAPE && active) {
    canceled = true;
    finishing = 1;
    g_atomic_int_set(&stop, 2);
    redraw();
    return;
  }
  if (e == INK_ESCAPE)
    return;
  switch (ink_event(e)) {
  case INK_NONE:
    if (e == INK_HANDS_FREE)
      redraw();
    break;
  case INK_START:
    target = focused();
    if (target <= PointerRoot) {
      ink_event(INK_RESET);
      show("Focus a text field");
      return;
    }
    canceled = false;
    active = 1;
    g_atomic_int_set(&stop, 0);
    level = 0;
    show(NULL);
    g_thread_unref(g_thread_new("dictate", capture, NULL));
    break;
  case INK_FINISH:
    finishing = 1;
    g_atomic_int_set(&stop, 1);
    redraw();
    break;
  }
}
static gboolean click(GtkWidget *widget, GdkEventButton *ev, gpointer arg) {
  // A click on Ink isn't a click somewhere else in the text.
  typed = typed_before;
  if (ev->button == 3)
    menu_popup(NULL, ev->button, ev->time, NULL);
  else if (ev->button == 1)
    input(INK_CLICK);
  return TRUE;
}
// Raw modifier events work without stealing ordinary Ctrl/Super shortcuts.
static GdkFilterReturn keys(GdkXEvent *native, GdkEvent *event, gpointer arg) {
  static bool ctrl, super, space;
  XEvent *x = native;
  if (guiding)
    return GDK_FILTER_CONTINUE;
  if (x->type != GenericEvent || x->xcookie.extension != xi || !x->xcookie.data)
    return GDK_FILTER_CONTINUE;
  int type = x->xcookie.evtype;
  if (type == XI_RawButtonPress) {
    typed_before = typed;
    typed = true;
    return GDK_FILTER_CONTINUE;
  }
  if (type != XI_RawKeyPress && type != XI_RawKeyRelease)
    return GDK_FILTER_CONTINUE;
  XIRawEvent *raw = x->xcookie.data;
  if (raw->flags & XIKeyRepeat)
    return GDK_FILTER_CONTINUE;
  KeySym sym = XkbKeycodeToKeysym(display, raw->detail, 0, 0);
  bool down = type == XI_RawKeyPress, was = ctrl && super;
  if (sym == XK_Control_L || sym == XK_Control_R)
    ctrl = down;
  else if (sym == XK_Super_L || sym == XK_Super_R)
    super = down;
  else if (sym == XK_space) {
    if (down && !space && was)
      input(INK_HANDS_FREE);
    space = down;
  } else if (sym == XK_Escape && down)
    input(INK_ESCAPE);
  else {
    // Not the Ctrl+V that Ink sends itself.
    if (down && !token)
      typed = true;
    if (down && was)
      input(INK_ESCAPE);
  }
  if (was != (ctrl && super))
    input(was ? INK_UP : INK_DOWN);
  return GDK_FILTER_CONTINUE;
}
int main(int argc, char **argv) {
  gdk_set_allowed_backends("x11");
  gtk_init(&argc, &argv);
  if (!alone())
    return 0;
  if (!g_strcmp0(g_getenv("XDG_SESSION_TYPE"), "wayland"))
    return refuse("Ink needs an Xorg session.",
                  "On Wayland an app can’t see the shortcut or type into other "
                  "apps. Log out, choose “Xorg” or “X11” on the login screen "
                  "and open Ink again.");
  if (!setup())
    return refuse("The language file is missing or damaged.",
                  "Keep the Setup folder beside Ink, or install Ink again.");
  display = GDK_DISPLAY_XDISPLAY(gdk_display_get_default());
  int first, error, major = 2, minor = 0;
  if (!XQueryExtension(display, "XInputExtension", &xi, &first, &error) ||
      !XTestQueryExtension(display, &first, &error, &major, &minor))
    return refuse("This X server is missing an extension Ink needs.",
                  "Ink uses XInput 2 and XTEST for its shortcut and typing.");
  unsigned char bits[XIMaskLen(XI_RawKeyRelease)] = {0};
  XISetMask(bits, XI_RawKeyPress);
  XISetMask(bits, XI_RawKeyRelease);
  XISetMask(bits, XI_RawButtonPress);
  XIEventMask mask = {XIAllMasterDevices, sizeof bits, bits};
  XISelectEvents(display, DefaultRootWindow(display), &mask, 1);
  gdk_window_add_filter(NULL, keys, NULL);
  panel = gtk_window_new(GTK_WINDOW_TOPLEVEL);
  GtkWindow *win = GTK_WINDOW(panel);
  gtk_window_set_title(win, "Ink");
  gtk_window_set_accept_focus(win, FALSE);
  gtk_window_set_focus_on_map(win, FALSE);
  gtk_window_set_decorated(win, FALSE);
  gtk_window_set_keep_above(win, TRUE);
  gtk_window_set_skip_taskbar_hint(win, TRUE);
  gtk_window_set_skip_pager_hint(win, TRUE);
  gtk_window_stick(win);
  gtk_widget_set_app_paintable(panel, TRUE);
  GdkVisual *v = gdk_screen_get_rgba_visual(gtk_widget_get_screen(panel));
  if (v)
    gtk_widget_set_visual(panel, v);
  gtk_widget_add_events(panel, GDK_BUTTON_PRESS_MASK);
  g_signal_connect(panel, "button-press-event", G_CALLBACK(click), NULL);
  g_signal_connect(panel, "draw", G_CALLBACK(draw), NULL);
  redraw();
  gtk_widget_show_all(panel);
  tray = gtk_status_icon_new_from_icon_name("audio-input-microphone");
  gtk_status_icon_set_tooltip_text(tray, "Ink by Cleanseal");
  g_signal_connect(tray, "popup-menu", G_CALLBACK(menu_popup), NULL);
  gtk_main();
  return 0;
}
