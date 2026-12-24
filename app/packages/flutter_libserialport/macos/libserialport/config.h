/* macOS settings for libserialport 0.1.1 (replaces the autoconf output). */
#define HAVE_CLOCK_GETTIME 1
#define HAVE_REALPATH 1
#define HAVE_FLOCK 1
#define HAVE_SYS_FILE_H 1
#define SP_API __attribute__((visibility("default")))
#define SP_PRIV __attribute__((visibility("hidden")))
#define SP_PACKAGE_VERSION_MAJOR 0
#define SP_PACKAGE_VERSION_MINOR 1
#define SP_PACKAGE_VERSION_MICRO 1
#define SP_PACKAGE_VERSION_STRING "0.1.1"
#define SP_LIB_VERSION_CURRENT 1
#define SP_LIB_VERSION_REVISION 0
#define SP_LIB_VERSION_AGE 1
#define SP_LIB_VERSION_STRING "1:0:1"
