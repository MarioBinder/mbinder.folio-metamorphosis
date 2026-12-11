#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <webkit2/webkit2.h>

struct scheme_handler {
    WebKitURISchemeRequestCallback callback;
    gpointer data;
    GDestroyNotify destroy;
};

static const char dock_title[] = "Metamorphosis dock";
static const char expanded_title[] = "Metamorphosis dock expanded";

static int is_metamorphosis(void) {
    return strcmp(program_invocation_short_name, "metamorphosis") == 0;
}

__attribute__((constructor))
static void restore_preload_for_child_processes(void) {
    if (!is_metamorphosis()) {
        return;
    }
    const char *previous = getenv("MORPH_PREVIOUS_LD_PRELOAD");
    if (previous != NULL && *previous != '\0') {
        setenv("LD_PRELOAD", previous, 1);
    } else {
        unsetenv("LD_PRELOAD");
    }
    unsetenv("MORPH_PREVIOUS_LD_PRELOAD");
}

static gboolean is_dock_title(const gchar *title) {
    return title != NULL && (strcmp(title, dock_title) == 0 || strcmp(title, expanded_title) == 0);
}

static gint saved_dock_size(void) {
    const gint default_size = 600;
    const char *state_home = getenv("XDG_STATE_HOME");
    const gboolean use_xdg = state_home != NULL && *state_home != '\0';
    const char *base = use_xdg ? state_home : getenv("HOME");
    const char *suffix = use_xdg ? "" : "/.local/state";
    char *path = NULL;
    if (base == NULL || asprintf(&path, "%s%s/morph/omarchy-dock-size", base, suffix) < 0) {
        return default_size;
    }

    FILE *file = fopen(path, "r");
    free(path);
    if (file == NULL) return default_size;

    char line[32];
    const gboolean read = fgets(line, sizeof(line), file) != NULL && (strchr(line, '\n') != NULL || feof(file));
    fclose(file);
    if (!read || line[0] < '0' || line[0] > '9') return default_size;

    char *end;
    errno = 0;
    const long size = strtol(line, &end, 10);
    if (errno != 0 || size < 320 || size > 32768 || (*end != '\0' && strcmp(end, "\n") != 0)) {
        return default_size;
    }
    return (gint)size;
}

void gtk_window_set_resizable(GtkWindow *window, gboolean resizable) {
    __typeof__(gtk_window_set_resizable) *set_resizable = dlsym(RTLD_NEXT, "gtk_window_set_resizable");
    if (set_resizable == NULL) {
        return;
    }
    if (!resizable && is_metamorphosis()) {
        __typeof__(gtk_window_get_title) *get_title = dlsym(RTLD_NEXT, "gtk_window_get_title");
        resizable = get_title != NULL && is_dock_title(get_title(window));
    }
    set_resizable(window, resizable);
}

void gtk_window_resize(GtkWindow *window, gint width, gint height) {
    __typeof__(gtk_window_resize) *resize = dlsym(RTLD_NEXT, "gtk_window_resize");
    if (resize == NULL) return;

    /* Metamorphosis 1.3.0 requests 96 when idle and 560 for its picker. Tell
     * Hyprland which is active so that a picker resize cannot become the preference. */
    if (width == height && (width == 96 || width == 560) && is_metamorphosis()) {
        __typeof__(gtk_window_get_title) *get_title = dlsym(RTLD_NEXT, "gtk_window_get_title");
        __typeof__(gtk_window_set_title) *set_title = dlsym(RTLD_NEXT, "gtk_window_set_title");
        if (get_title != NULL && set_title != NULL && is_dock_title(get_title(window))) {
            if (width == 96) {
                width = height = saved_dock_size();
                set_title(window, dock_title);
            } else {
                set_title(window, expanded_title);
            }
        }
    }
    resize(window, width, height);
}

/* Serve only the pinned local dock script and its stylesheet. The application still handles its HTML,
 * including its Content Security Policy, and every other resource. */
static gboolean serve_dock_asset(WebKitURISchemeRequest *request) {
    __typeof__(webkit_uri_scheme_request_get_uri) *get_uri = dlsym(RTLD_NEXT, "webkit_uri_scheme_request_get_uri");
    __typeof__(webkit_uri_scheme_request_get_http_method) *get_method = dlsym(RTLD_NEXT, "webkit_uri_scheme_request_get_http_method");
    if (get_uri == NULL || get_method == NULL) {
        return FALSE;
    }
    const gchar *uri = get_uri(request);
    const gchar *method = get_method(request);
    if (uri == NULL || method == NULL || strcmp(method, "GET") != 0) {
        return FALSE;
    }

    const char *path, *mime;
    if (strcmp(uri, "tauri://localhost/dock.js") == 0) {
        path = getenv("MORPH_DOCK_SCRIPT");
        mime = "application/javascript";
    } else if (strcmp(uri, "tauri://localhost/omarchy-dock.css") == 0) {
        path = getenv("MORPH_DOCK_THEME");
        mime = "text/css";
    } else {
        return FALSE;
    }
    if (path == NULL || *path == '\0') {
        return FALSE;
    }

    __typeof__(g_file_get_contents) *read_file = dlsym(RTLD_NEXT, "g_file_get_contents");
    __typeof__(g_free) *free_data = dlsym(RTLD_NEXT, "g_free");
    __typeof__(g_memory_input_stream_new_from_data) *new_stream = dlsym(RTLD_NEXT, "g_memory_input_stream_new_from_data");
    __typeof__(webkit_uri_scheme_request_finish) *finish = dlsym(RTLD_NEXT, "webkit_uri_scheme_request_finish");
    __typeof__(g_object_unref) *unref = dlsym(RTLD_NEXT, "g_object_unref");
    if (read_file == NULL || free_data == NULL || new_stream == NULL || finish == NULL || unref == NULL) {
        return FALSE;
    }

    gchar *content = NULL;
    gsize length = 0;
    if (!read_file(path, &content, &length, NULL)) {
        return FALSE;
    }
    GInputStream *stream = new_stream(content, (gssize) length, free_data);
    finish(request, stream, (gint64) length, mime);
    unref(stream);
    return TRUE;
}

static void handle_scheme_request(WebKitURISchemeRequest *request, gpointer user_data) {
    struct scheme_handler *handler = user_data;
    if (!serve_dock_asset(request)) {
        handler->callback(request, handler->data);
    }
}

static void destroy_scheme_handler(gpointer user_data) {
    struct scheme_handler *handler = user_data;
    if (handler->destroy != NULL) {
        handler->destroy(handler->data);
    }
    free(handler);
}

void webkit_web_context_register_uri_scheme(WebKitWebContext *context,
                                           const gchar *scheme,
                                           WebKitURISchemeRequestCallback callback,
                                           gpointer user_data,
                                           GDestroyNotify destroy) {
    __typeof__(webkit_web_context_register_uri_scheme) *register_scheme =
        dlsym(RTLD_NEXT, "webkit_web_context_register_uri_scheme");
    if (register_scheme == NULL) {
        return;
    }
    if (is_metamorphosis() && strcmp(scheme, "tauri") == 0 && getenv("MORPH_DOCK_SCRIPT") != NULL) {
        struct scheme_handler *handler = malloc(sizeof(*handler));
        if (handler != NULL) {
            *handler = (struct scheme_handler) { callback, user_data, destroy };
            register_scheme(context, scheme, handle_scheme_request, handler, destroy_scheme_handler);
            return;
        }
    }
    register_scheme(context, scheme, callback, user_data, destroy);
}
