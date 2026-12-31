// X11 notification area. Some shells have no host; right-clicking the edge also
// opens this menu.
static GtkStatusIcon *tray;
static bool guiding;
static gboolean intro_tick(GtkWidget *widget, GdkFrameClock *clock,
                           gpointer data) {
  gint64 now = gdk_frame_clock_get_frame_time(clock);
  gint64 *start = data;
  if (!*start)
    *start = now;
  double u = MIN(1., (now - *start) / 650000.);
  gtk_widget_set_opacity(widget, .15 + .85 * (1. - pow(1. - u, 3)));
  return u < 1.;
}
static gboolean guide_page(bool welcome) {
  GtkWidget *dialog = gtk_dialog_new_with_buttons(
      "Ink by Cleanseal", NULL, GTK_DIALOG_MODAL, welcome ? "Quit" : "Close",
      GTK_RESPONSE_CANCEL, welcome ? "Continue" : "Got it", GTK_RESPONSE_OK,
      NULL);
  GtkWidget *box = gtk_dialog_get_content_area(GTK_DIALOG(dialog));
  gtk_container_set_border_width(GTK_CONTAINER(box), 28);
  gtk_box_set_spacing(GTK_BOX(box), 16);
  GtkWidget *title = gtk_label_new(NULL);
  gtk_label_set_markup(
      GTK_LABEL(title),
      welcome ? "<span foreground='#ff4b13' size='24000'><b>Welcome to "
                "Ink.</b></span>"
              : "<span size='19000'><b>Set up dictation on Linux</b></span>");
  GtkWidget *body = gtk_label_new(
      welcome
          ? "Thanks for installing Ink. Speak where you’d type.\nTranscription "
            "stays on this computer, even offline."
          : "1. Use an X11 session. In Sound → Input, select your microphone, "
            "unmute it and check the input meter. Ink uses PulseAudio or "
            "PipeWire-Pulse.\n\n2. Click a text field. Hold Ctrl + Super, "
            "speak and release. Add Space for hands-free, or click the edge "
            "bar if your desktop uses that shortcut.\n\n3. Press Esc to "
            "cancel. Right-click the edge or tray icon for setup and Quit.");
  gtk_label_set_line_wrap(GTK_LABEL(body), TRUE);
  gtk_label_set_max_width_chars(GTK_LABEL(body), 50);
  gtk_label_set_xalign(GTK_LABEL(title), 0);
  gtk_label_set_xalign(GTK_LABEL(body), 0);
  gtk_box_pack_start(GTK_BOX(box), title, FALSE, FALSE, 0);
  gtk_box_pack_start(GTK_BOX(box), body, FALSE, FALSE, 0);
  gboolean animations = FALSE;
  g_object_get(gtk_settings_get_default(), "gtk-enable-animations", &animations,
               NULL);
  if (animations) {
    gtk_widget_set_opacity(box, .15);
    gtk_widget_add_tick_callback(box, intro_tick, g_new0(gint64, 1), g_free);
  }
  gtk_dialog_set_default_response(GTK_DIALOG(dialog), GTK_RESPONSE_OK);
  gtk_widget_show_all(dialog);
  int result = gtk_dialog_run(GTK_DIALOG(dialog));
  gtk_widget_destroy(dialog);
  return result == GTK_RESPONSE_OK;
}
static void guide(GtkMenuItem *item, gpointer data) {
  if (active || guiding)
    return;
  guiding = true;
  guide_page(false);
  guiding = false;
}
static void set_language(GtkCheckMenuItem *item, gpointer to) {
  int choice = GPOINTER_TO_INT(to);
  if (!gtk_check_menu_item_get_active(item) || choice == lang || active)
    return;
  show(!change(choice) ? "Setup folder not found"
       : choice        ? "Now listening for Hindi"
                       : "Now listening for English");
}
static void quit_ink(GtkMenuItem *item, gpointer data) {
  if (!active && !token)
    gtk_main_quit();
}
static void menu_popup(GtkStatusIcon *icon, guint button, guint when,
                       gpointer data) {
  GtkWidget *menu = gtk_menu_new();
  GtkWidget *help = gtk_menu_item_new_with_label("Setup & Microphone…");
  GtkWidget *quit = gtk_menu_item_new_with_label("Quit Ink");
  gtk_widget_set_sensitive(help, !active && !guiding);
  gtk_widget_set_sensitive(quit, !active && !token);
  GSList *group = NULL;
  const char *names[] = {"English", "हिन्दी (Hindi)"};
  for (int i = 0; i < 2; i++) {
    GtkWidget *item = gtk_radio_menu_item_new_with_label(group, names[i]);
    group = gtk_radio_menu_item_get_group(GTK_RADIO_MENU_ITEM(item));
    gtk_check_menu_item_set_active(GTK_CHECK_MENU_ITEM(item), i == lang);
    gtk_widget_set_sensitive(item, !active && !token && !guiding);
    g_signal_connect(item, "toggled", G_CALLBACK(set_language),
                     GINT_TO_POINTER(i));
    gtk_menu_shell_append(GTK_MENU_SHELL(menu), item);
  }
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), gtk_separator_menu_item_new());
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), help);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), quit);
  g_signal_connect(help, "activate", G_CALLBACK(guide), NULL);
  g_signal_connect(quit, "activate", G_CALLBACK(quit_ink), NULL);
  g_signal_connect_swapped(menu, "selection-done",
                           G_CALLBACK(gtk_widget_destroy), menu);
  gtk_widget_show_all(menu);
  gtk_menu_popup(GTK_MENU(menu), NULL, NULL,
                 icon ? gtk_status_icon_position_menu : NULL, icon, button,
                 when);
}
