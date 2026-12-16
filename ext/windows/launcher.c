// citron.exe of the portable Windows package (rake windows_release). It runs
// the bundled ruby\bin\ruby.exe on citron\bin\citron, both next to this file,
// with the rest of this process's command line, and returns Ruby's exit code.
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <wchar.h>

// Skip argv[0] the way the C runtime parses it: up to the closing quote, or
// up to the first space or tab.
static const wchar_t *arguments(const wchar_t *p) {
    if (*p == L'"') {
        for (++p; *p && *p != L'"'; ++p) {}
        if (*p) ++p;
    } else {
        while (*p && *p != L' ' && *p != L'\t') ++p;
    }
    while (*p == L' ' || *p == L'\t') ++p;
    return p;
}

// Ctrl+C also reaches Ruby through the shared console. A handler routine,
// unlike SetConsoleCtrlHandler(NULL, TRUE), is not inherited by Ruby.
static BOOL WINAPI wait_for_ruby(DWORD event) {
    (void)event;
    return TRUE;
}

int wmain(void) {
    wchar_t dir[MAX_PATH];
    DWORD n = GetModuleFileNameW(NULL, dir, MAX_PATH);
    wchar_t *slash = n && n < MAX_PATH ? wcsrchr(dir, L'\\') : NULL;
    if (!slash) {
        fputs("citron: cannot find the directory of citron.exe\n", stderr);
        return 1;
    }
    *slash = 0;

    const wchar_t *args = arguments(GetCommandLineW());
    size_t size = 2 * wcslen(dir) + wcslen(args) + 64;
    wchar_t *command = malloc(size * sizeof(*command));
    if (!command) return 1;
    swprintf(command, size, L"\"%ls\\ruby\\bin\\ruby.exe\" \"%ls\\citron\\bin\\citron\" %ls", dir, dir, args);

    // Settings for another Ruby would load its libraries and gems instead.
    static const wchar_t *const unset[] = {L"RUBYOPT", L"RUBYLIB", L"GEM_HOME", L"GEM_PATH"};
    for (size_t i = 0; i < sizeof(unset) / sizeof(*unset); ++i) SetEnvironmentVariableW(unset[i], NULL);

    SetConsoleCtrlHandler(wait_for_ruby, TRUE);
    STARTUPINFOW startup = {.cb = sizeof(startup)};
    PROCESS_INFORMATION process;
    if (!CreateProcessW(NULL, command, NULL, NULL, TRUE, 0, NULL, NULL, &startup, &process)) {
        fwprintf(stderr, L"citron: cannot start %ls\\ruby\\bin\\ruby.exe (Windows error %lu)\n", dir, GetLastError());
        return 1;
    }
    WaitForSingleObject(process.hProcess, INFINITE);
    DWORD code = 1;
    GetExitCodeProcess(process.hProcess, &code);
    CloseHandle(process.hThread);
    CloseHandle(process.hProcess);
    return (int)code;
}
