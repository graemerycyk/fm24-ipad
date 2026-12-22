// libSystem on iOS: path redirects, case-insensitive paths, crash-site logging.
#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <dirent.h>
#import <fcntl.h>
#import <stdarg.h>
#import <stdio.h>
#import <sys/stat.h>
#import <signal.h>
#import <objc/runtime.h>
#import <sys/ucontext.h>
#import <unistd.h>
#import <stdio.h>
#import <stdatomic.h>
#undef NSLog
#define NSLog(...) do { fprintf(stderr, "%s\n", [NSString stringWithFormat:__VA_ARGS__].UTF8String); fflush(stderr); } while (0)


// MARK: Path redirects (Info.plist SHIMPathRedirects: {"/Resources/Packages": "Documents/packages"})
// Big game data lives in the app's Documents (copied once for an in-place update) instead of
// the bundle. Any path containing a key (case-insensitive) is rewritten from that point to
// <home>/<value>. Covers the libc file calls Mac games use.

static NSDictionary<NSString *, NSString *> *Redirects(void) {
    static NSDictionary *r;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ r = NSBundle.mainBundle.infoDictionary[@"SHIMPathRedirects"] ?: @{}; });
    return r;
}

static const char *FixCase(const char *path, char *buf, size_t size);

// Returns path itself, or a rewritten copy in buf (redirects, then case-insensitive matching).
static const char *RedirectOnly(const char *path, char *buf, size_t size);
static const char *Redirect(const char *path, char *buf, size_t size) {
    if (!path) return path;
    char tmp[PATH_MAX];
    const char *p = RedirectOnly(path, tmp, sizeof tmp);
    const char *f = FixCase(p, buf, size);
    if (f == p && p == tmp) { strlcpy(buf, tmp, size); return buf; }
    return f;
}
// Info.plist SHIMAppParentRedirect = "Documents/<game>": games that keep data next to their .app
// (Cyberpunk: archive/, engine/, r6/) see the iOS install folder there, which is read-only and
// changes per install. Paths in the app's parent folder (other than the app) go to <home>/<value>.
static const char *AppParentRedirect(const char *path, char *buf, size_t size) {
    static char parent[PATH_MAX], privParent[PATH_MAX], app[NAME_MAX + 1];
    static size_t parentLen, privLen;
    static NSString *target;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        target = NSBundle.mainBundle.infoDictionary[@"SHIMAppParentRedirect"];
        char exe[PATH_MAX]; uint32_t n = sizeof exe;
        int (*actualPath)(char *, uint32_t *) = dlsym(dlopen("/usr/lib/libSystem.B.dylib", RTLD_LAZY), "_NSGetExecutablePath");
        if (!target || !actualPath || actualPath(exe, &n)) return;
        NSString *appPath = @(exe).stringByDeletingLastPathComponent;            // .../<UUID>/X.app
        strlcpy(app, appPath.lastPathComponent.fileSystemRepresentation, sizeof app);
        strlcpy(parent, appPath.stringByDeletingLastPathComponent.fileSystemRepresentation, sizeof parent);
        if (!strncmp(parent, "/private/", 9)) strlcpy(privParent, parent + 8, sizeof privParent);
        else snprintf(privParent, sizeof privParent, "/private%s", parent);
        parentLen = strlen(parent); privLen = strlen(privParent);
    });
    if (!target || !parentLen || !path) return path;
    const char *rest = NULL;
    if (!strncmp(path, parent, parentLen) && path[parentLen] == '/') rest = path + parentLen + 1;
    else if (!strncmp(path, privParent, privLen) && path[privLen] == '/') rest = path + privLen + 1;
    if (!rest || (!strncmp(rest, app, strlen(app)) && (rest[strlen(app)] == '/' || !rest[strlen(app)]))) return path;
    snprintf(buf, size, "%s/%s/%s", NSHomeDirectory().fileSystemRepresentation, target.UTF8String, rest);
    return buf;
}

static const char *RedirectOnly(const char *path, char *buf, size_t size) {
    const char *a = AppParentRedirect(path, buf, size);
    if (a != path) return a;
    if (!path || !Redirects().count) return path;
    for (NSString *key in Redirects()) {
        const char *hit = strcasestr(path, key.UTF8String);
        if (!hit) continue;
        snprintf(buf, size, "%s/%s%s", NSHomeDirectory().fileSystemRepresentation, Redirects()[key].UTF8String, hit + key.length);
        return buf;
    }
    return path;
}

static void *RealLibc(const char *name);

// Mac file systems ignore case and Mac games rely on it (Crimson Desert lowercases its whole
// save path). For paths inside the app container, match each component case-insensitively
// against the disk, like macOS. Only runs when the exact path doesn't exist.
static const char *FixCase(const char *path, char *buf, size_t size) {
    static char home[PATH_MAX], privHome[PATH_MAX];
    static size_t homeLen, privLen;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        strlcpy(home, NSHomeDirectory().fileSystemRepresentation, sizeof home);  // /private/var/mobile/... or /var/...
        if (!strncmp(home, "/private/", 9)) strlcpy(privHome, home + 8, sizeof privHome);       // /var/...
        else snprintf(privHome, sizeof privHome, "/private%s", home);
        homeLen = strlen(home); privLen = strlen(privHome);
    });
    size_t prefix = 0;
    if (!strncasecmp(path, home, homeLen)) prefix = homeLen;
    else if (!strncasecmp(path, privHome, privLen)) prefix = privLen;
    else return path;
    static int (*realAccess)(const char *, int);
    if (!realAccess) realAccess = RealLibc("access");
    if (realAccess(path, F_OK) == 0) return path;
    static DIR *(*realOpendir)(const char *);
    if (!realOpendir) realOpendir = RealLibc("opendir");
    char out[PATH_MAX];
    strlcpy(out, home, sizeof out);
    const char *rest = path + prefix;
    while (*rest == '/') rest++;
    while (*rest) {
        const char *slash = strchr(rest, '/');
        size_t len = slash ? (size_t)(slash - rest) : strlen(rest);
        char comp[NAME_MAX + 1];
        snprintf(comp, sizeof comp, "%.*s", (int)len, rest);
        char probe[PATH_MAX];
        snprintf(probe, sizeof probe, "%s/%s", out, comp);
        if (realAccess(probe, F_OK) != 0) {
            DIR *d = realOpendir(out);
            struct dirent *e;
            while (d && (e = readdir(d))) if (!strcasecmp(e->d_name, comp)) { strlcpy(comp, e->d_name, sizeof comp); break; }
            if (d) closedir(d);
        }
        strlcat(out, "/", sizeof out);
        strlcat(out, comp, sizeof out);
        rest += len;
        while (*rest == '/') rest++;
    }
    strlcpy(buf, out, size);
    return buf;
}

static void *RealLibc(const char *name) {
    static void *h;
    if (!h) h = dlopen("/usr/lib/libSystem.B.dylib", RTLD_LAZY);
    return dlsym(h, name);
}

#define REAL(ret, name, ...) static ret (*real)(__VA_ARGS__); if (!real) real = RealLibc(name)

#define EXPORT __attribute__((visibility("default")))

EXPORT int open(const char *path, int flags, ...) {
    REAL(int, "open", const char *, int, ...);
    int mode = 0;
    if (flags & O_CREAT) { va_list ap; va_start(ap, flags); mode = va_arg(ap, int); va_end(ap); }
    char buf[PATH_MAX]; const char *resolved = Redirect(path, buf, sizeof buf);
    int r = real(resolved, flags, mode);
    return r;
}
EXPORT FILE *fopen(const char *path, const char *m) { REAL(FILE *, "fopen", const char *, const char *); char buf[PATH_MAX];
    const char *resolved = Redirect(path, buf, sizeof buf); FILE *f = real(resolved, m);
    return f; }
EXPORT int stat(const char *path, struct stat *st) {
    REAL(int, "stat", const char *, struct stat *); char buf[PATH_MAX];
    int r = real(Redirect(path, buf, sizeof buf), st); return r;
}
EXPORT int access(const char *path, int m) {
    REAL(int, "access", const char *, int); char buf[PATH_MAX];
    int r = real(Redirect(path, buf, sizeof buf), m); return r;
}
EXPORT DIR *opendir(const char *path) { REAL(DIR *, "opendir", const char *); char buf[PATH_MAX]; return real(Redirect(path, buf, sizeof buf)); }
EXPORT int mkdir(const char *path, mode_t m) { REAL(int, "mkdir", const char *, mode_t); char buf[PATH_MAX]; return real(Redirect(path, buf, sizeof buf), m); }
EXPORT int rmdir(const char *path) { REAL(int, "rmdir", const char *); char buf[PATH_MAX]; return real(Redirect(path, buf, sizeof buf)); }
EXPORT int unlink(const char *path) { REAL(int, "unlink", const char *); char buf[PATH_MAX]; return real(Redirect(path, buf, sizeof buf)); }
EXPORT int remove(const char *path) { REAL(int, "remove", const char *); char buf[PATH_MAX]; return real(Redirect(path, buf, sizeof buf)); }
EXPORT int chdir(const char *path) {
    REAL(int, "chdir", const char *);
    char buf[PATH_MAX];
    const char *p = Redirect(path, buf, sizeof buf);
    return real(p);
}
// Mac games derive their folders from the executable path; report the Mac layout like
// -[NSBundle executablePath] does (the real binary sits at the bundle root, see convert_app.py).
EXPORT int _NSGetExecutablePath(char *out, uint32_t *size) {
    REAL(int, "_NSGetExecutablePath", char *, uint32_t *);
    char exe[PATH_MAX]; uint32_t n = sizeof exe;
    if (real(exe, &n) != 0) return real(out, size);
    NSString *root = NSBundle.mainBundle.infoDictionary[@"SHIMMacRoot"];
    NSString *path = @(exe);
    if (root) path = [NSString stringWithFormat:@"%@/%@/Contents/MacOS/%@",
                      path.stringByDeletingLastPathComponent, root, path.lastPathComponent];
    const char *c = path.fileSystemRepresentation;
    if (strlen(c) + 1 > *size) { *size = (uint32_t)strlen(c) + 1; return -1; }
    strlcpy(out, c, *size);
    return 0;
}
// Foundation's chdir doesn't come through the export above (No Man's Sky: changeCurrentDirectoryPath:
// <bundle>/Contents/Resources/GAMEDATA, then opens gpu.cfg relative to it).
// Leave Foundation file existence checks alone during NSBundle initialisation.
// Redirect C file access only inside this development build.
EXPORT int rename(const char *a, const char *b) {
    REAL(int, "rename", const char *, const char *);
    char b1[PATH_MAX], b2[PATH_MAX]; return real(Redirect(a, b1, sizeof b1), Redirect(b, b2, sizeof b2));
}
EXPORT char *shim_realpath(const char *path, char *out) __asm__("_realpath$DARWIN_EXTSN");
char *shim_realpath(const char *path, char *out) {
    REAL(char *, "realpath$DARWIN_EXTSN", const char *, char *); char buf[PATH_MAX]; return real(Redirect(path, buf, sizeof buf), out);
}
