// Standalone test: cc -std=c11 -D_DEFAULT_SOURCE -I runtime tests/path_case.c -o /tmp/bl_path_case_test
#include "bl_path_case.h"
#include <assert.h>
#include <stdlib.h>
#include <unistd.h>

static char root[] = "/tmp/bl-case-XXXXXX";
static char path[1024];

static void set_path(const char *suffix)
{
    int n = snprintf(path, sizeof path, "%s/%s", root, suffix);
    assert(n > 0 && (size_t)n < sizeof path);
}

static void dir(const char *suffix)
{
    set_path(suffix);
    assert(mkdir(path, 0700) == 0);
}

static void file(const char *suffix)
{
    set_path(suffix);
    FILE *f = fopen(path, "w");
    assert(f && fclose(f) == 0);
}

static void resolve(const char *input, const char *expected)
{
    char want[1024];
    snprintf(want, sizeof want, "%s/%s", root, expected);
    set_path(input);
    assert(bl_resolve_path_case(path, strlen(root)));
    assert(!strcmp(path, want));
}

int main(void)
{
    assert(mkdtemp(root));
    dir("Vampire");
    dir("Vampire/CFG");
    file("Vampire/CFG/Config.cfg");
    dir("Unofficial_Patch");
    dir("Saves");
    dir("Saves/vampire");
    dir("Saves/vampire/SAVE");
    file("Saves/vampire/SAVE/Slot01.HL1");

    set_path("vampire");
    struct stat st;
    int sensitive = stat(path, &st) != 0;
    resolve("Vampire/CFG/Config.cfg", "Vampire/CFG/Config.cfg");
    resolve("vampire/cfg/config.cfg", sensitive ? "Vampire/CFG/Config.cfg" : "vampire/cfg/config.cfg");
    resolve("unofficial_patch/NewFolder/NewFile", sensitive ? "Unofficial_Patch/NewFolder/NewFile" : "unofficial_patch/NewFolder/NewFile");
    resolve("Vampire/CFG/New.cfg", "Vampire/CFG/New.cfg");
    resolve("Saves/Vampire/save/slot01.hl1", sensitive ? "Saves/vampire/SAVE/Slot01.HL1" : "Saves/Vampire/save/slot01.hl1");
    resolve("Missing/Sub/file", "Missing/Sub/file");
    if (sensitive) {
        dir("vampire");
        resolve("Vampire/CFG/Config.cfg", "Vampire/CFG/Config.cfg");
        set_path("VAMPIRE");
        assert(!bl_resolve_path_case(path, strlen(root)) && errno == EEXIST);
        set_path("vampire"); assert(rmdir(path) == 0);
    }

    set_path("Saves/vampire/SAVE/Slot01.HL1"); assert(unlink(path) == 0);
    set_path("Saves/vampire/SAVE"); assert(rmdir(path) == 0);
    set_path("Saves/vampire"); assert(rmdir(path) == 0);
    set_path("Saves"); assert(rmdir(path) == 0);
    set_path("Unofficial_Patch"); assert(rmdir(path) == 0);
    set_path("Vampire/CFG/Config.cfg"); assert(unlink(path) == 0);
    set_path("Vampire/CFG"); assert(rmdir(path) == 0);
    set_path("Vampire"); assert(rmdir(path) == 0);
    assert(rmdir(root) == 0);
    puts("path case checks passed");
}
