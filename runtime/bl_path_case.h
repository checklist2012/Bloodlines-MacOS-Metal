#ifndef BL_PATH_CASE_H
#define BL_PATH_CASE_H

#include <dirent.h>
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <strings.h>
#include <sys/stat.h>

// Resolve existing components below a trusted host root, preserving a missing
// suffix for mkdir / create. Prefer exact matches; reject ambiguous folded
// matches rather than choosing a different file depending on directory order.
// Input is a normalized host path; Windows . and .. are handled before this.
static inline int bl_resolve_path_case(char *path, size_t root_len)
{
    struct stat st;
    if (lstat(path, &st) == 0) return 1;
    char *part = path + root_len;
    while (*part) {
        while (*part == '/') part++;
        if (!*part) break;
        char *end = part + strcspn(part, "/");
        char sep = *end;
        *end = 0;
        if (lstat(path, &st) != 0) {
            if (errno != ENOENT) { *end = sep; return 0; }
            // The parent is already resolved. Keep its trailing slash.
            char first = *part;
            *part = 0;
            DIR *dir = opendir(path);
            int err = errno;
            *part = first;
            if (!dir) {
                *end = sep;
                if (err == ENOENT) return 1;
                errno = err;
                return 0;
            }
            int matches = 0;
            struct dirent *entry;
            errno = 0;
            while ((entry = readdir(dir))) {
                if (strlen(entry->d_name) != (size_t)(end - part)) continue;
                if (strncasecmp(entry->d_name, part, (size_t)(end - part))) continue;
                if (++matches == 1) memcpy(part, entry->d_name, (size_t)(end - part));
                else break;
            }
            err = errno;
            closedir(dir);
            if (matches > 1) {
                *end = sep;
                fprintf(stderr, "[files] ambiguous case-insensitive path: %s\n", path);
                errno = EEXIST;
                return 0;
            }
            if (err) { *end = sep; errno = err; return 0; }
            if (!matches) { *end = sep; return 1; }
        }
        *end = sep;
        part = end;
    }
    return 1;
}
#endif
