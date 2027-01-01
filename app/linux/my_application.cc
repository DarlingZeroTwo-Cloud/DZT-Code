#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static FlMethodChannel* g_window_channel = nullptr;

// 窗口销毁后解除处理器，避免 user_data (GtkWindow*) 悬垂。
static void on_window_destroy(GtkWidget* widget, gpointer user_data) {
  if (g_window_channel != nullptr) {
    fl_method_channel_set_method_call_handler(g_window_channel, nullptr,
                                              nullptr, nullptr);
  }
}

static void respond_ok(FlMethodCall* call) {
  g_autoptr(FlMethodResponse) response =
      FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  fl_method_call_respond(call, response, nullptr);
}

// Flutter 自绘标题栏承担全部窗口控制；禁用系统/WM 装饰以避免出现两套关闭按钮。
static void window_method_call(FlMethodChannel* channel,
                               FlMethodCall* method_call,
                               gpointer user_data) {
  GtkWindow* window = GTK_WINDOW(user_data);
  const gchar* name = fl_method_call_get_name(method_call);
  FlValue* args = fl_method_call_get_args(method_call);

  if (g_strcmp0(name, "minimize") == 0) {
    gtk_window_iconify(window);
    respond_ok(method_call);
    return;
  }
  if (g_strcmp0(name, "toggleMaximize") == 0) {
    if (gtk_window_is_maximized(window)) {
      gtk_window_unmaximize(window);
    } else {
      gtk_window_maximize(window);
    }
    respond_ok(method_call);
    return;
  }
  if (g_strcmp0(name, "close") == 0) {
    // 先回复 MethodChannel，再让 GtkApplication 正常退出；
    // 直接 gtk_window_close 在无 WM 环境会先销毁窗口并留下悬垂引用。
    respond_ok(method_call);
    GtkApplication* app = gtk_window_get_application(window);
    if (app != nullptr) {
      g_application_quit(G_APPLICATION(app));
    } else {
      gtk_window_close(window);
    }
    return;
  }
  if (g_strcmp0(name, "move") == 0 &&
      fl_value_get_type(args) == FL_VALUE_TYPE_MAP) {
    FlValue* dx = fl_value_lookup_string(args, "dx");
    FlValue* dy = fl_value_lookup_string(args, "dy");
    gdouble move_x = 0.0;
    gdouble move_y = 0.0;
    if (fl_value_get_type(dx) == FL_VALUE_TYPE_FLOAT) {
      move_x = fl_value_get_float(dx);
    } else if (fl_value_get_type(dx) == FL_VALUE_TYPE_INT) {
      move_x = static_cast<gdouble>(fl_value_get_int(dx));
    }
    if (fl_value_get_type(dy) == FL_VALUE_TYPE_FLOAT) {
      move_y = fl_value_get_float(dy);
    } else if (fl_value_get_type(dy) == FL_VALUE_TYPE_INT) {
      move_y = static_cast<gdouble>(fl_value_get_int(dy));
    }
    gint x = 0;
    gint y = 0;
    gtk_window_get_position(window, &x, &y);
    gint scale = gtk_widget_get_scale_factor(GTK_WIDGET(window));
    gtk_window_move(window,
                    x + static_cast<gint>(move_x / scale),
                    y + static_cast<gint>(move_y / scale));
    respond_ok(method_call);
    return;
  }
  g_autoptr(FlMethodResponse) response =
      FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  fl_method_call_respond(method_call, response, nullptr);
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));

  // 不创建 GTK HeaderBar，也不使用系统标题栏：界面内已有完整的 VS Code 风格
  // 自绘标题栏（菜单 + 窗口按钮），避免双标题栏 / 双关闭按钮重叠。
  gtk_window_set_decorated(window, FALSE);
  gtk_window_set_title(window, "DZT Code");
  gtk_window_set_default_size(window, 1280, 720);
  g_signal_connect(window, "destroy", G_CALLBACK(on_window_destroy), nullptr);

  // 应用图标：以可执行文件位置为基准定位随 bundle 分发的
  // data/flutter_assets/assets/icon.png，对 deb/便携包均有效。
  {
    gchar* exe_path = g_file_read_link("/proc/self/exe", nullptr);
    if (exe_path != nullptr) {
      g_autofree gchar* exe_dir = g_path_get_dirname(exe_path);
      g_free(exe_path);
      g_autofree gchar* icon_file = g_build_filename(
          exe_dir, "data", "flutter_assets", "assets", "icon.png", nullptr);
      gtk_window_set_default_icon_from_file(icon_file, nullptr);
    }
  }

  gtk_widget_show(GTK_WIDGET(window));

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  // 注册窗口控制通道（最小化/最大化/关闭/拖动）。
  FlEngine* engine = fl_view_get_engine(view);
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  g_window_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(engine), "dzt_code/window",
      FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(g_window_channel,
                                            window_method_call,
                                            window,
                                            nullptr);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application, gchar*** arguments, int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
     g_warning("Failed to register: %s", error->message);
     *exit_status = 1;
     return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_object(&g_window_channel);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line = my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID,
                                     "flags", G_APPLICATION_NON_UNIQUE,
                                     nullptr));
}
