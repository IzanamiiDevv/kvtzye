#define WIN32_LEAN_AND_MEAN
#include <windows.h>

static HANDLE log_file = INVALID_HANDLE_VALUE;

static void write_bytes(const char *value, DWORD length) {
    DWORD written;
    if (log_file != INVALID_HANDLE_VALUE)
        WriteFile(log_file, value, length, &written, NULL);
}

static void write_text(const char *value) {
    DWORD length = 0;
    while (value[length])
        length++;
    write_bytes(value, length);
}

static void write_u32(DWORD value) {
    char digits[16];
    DWORD count = 0;
    if (!value) {
        write_text("0");
        return;
    }
    while (value && count < sizeof(digits)) {
        digits[count++] = (char)('0' + value % 10);
        value /= 10;
    }
    while (count)
        write_bytes(&digits[--count], 1);
}

static void write_hex32(DWORD value) {
    static const char hex[] = "0123456789ABCDEF";
    char output[8];
    DWORD index;
    for (index = 0; index < 8; index++) {
        output[7 - index] = hex[value & 0xF];
        value >>= 4;
    }
    write_bytes(output, 8);
}

static void write_wide(LPCWSTR value, DWORD characters) {
    char output[256];
    int converted;
    if (!characters)
        return;
    if (characters > 255)
        characters = 255;
    converted = WideCharToMultiByte(CP_UTF8, 0, value, (int)characters,
        output, sizeof(output), NULL, NULL);
    if (converted > 0)
        write_bytes(output, (DWORD)converted);
}

static void line_u32(const char *name, DWORD value) {
    write_text(name);
    write_u32(value);
    write_text("\r\n");
}

static void dump_token(HANDLE token) {
    DWORD needed = 0;
    DWORD returned = 0;
    TOKEN_ELEVATION_TYPE elevationType = TokenElevationTypeDefault;
    DWORD sessionId = 0;
    BYTE *buffer = (BYTE *)HeapAlloc(GetProcessHeap(), HEAP_ZERO_MEMORY, 16384);

    if (!buffer) {
        line_u32("HeapAllocError=", GetLastError());
        return;
    }

    if (GetTokenInformation(token, TokenElevationType, &elevationType,
            sizeof(elevationType), &returned))
        line_u32("ElevationType=", (DWORD)elevationType);
    if (GetTokenInformation(token, TokenSessionId, &sessionId,
            sizeof(sessionId), &returned))
        line_u32("SessionId=", sessionId);

    if (GetTokenInformation(token, TokenIntegrityLevel, buffer,
            16384, &needed)) {
        TOKEN_MANDATORY_LABEL *label = (TOKEN_MANDATORY_LABEL *)buffer;
        UCHAR count = *GetSidSubAuthorityCount(label->Label.Sid);
        line_u32("IntegrityRid=", *GetSidSubAuthority(label->Label.Sid, count - 1));
    }

    needed = 0;
    if (GetTokenInformation(token, TokenGroups, buffer, 16384, &needed)) {
        TOKEN_GROUPS *groups = (TOKEN_GROUPS *)buffer;
        BYTE adminSid[SECURITY_MAX_SID_SIZE];
        DWORD adminSidSize = sizeof(adminSid);
        DWORD index;
        if (CreateWellKnownSid(WinBuiltinAdministratorsSid, NULL,
                adminSid, &adminSidSize)) {
            for (index = 0; index < groups->GroupCount; index++) {
                if (EqualSid(groups->Groups[index].Sid, adminSid)) {
                    write_text("AdministratorsAttributes=0x");
                    write_hex32(groups->Groups[index].Attributes);
                    write_text("\r\n");
                    break;
                }
            }
        }
    }

    needed = 0;
    if (GetTokenInformation(token, TokenPrivileges, buffer, 16384, &needed)) {
        TOKEN_PRIVILEGES *privileges = (TOKEN_PRIVILEGES *)buffer;
        DWORD index;
        write_text("Privileges:\r\n");
        for (index = 0; index < privileges->PrivilegeCount; index++) {
            WCHAR name[128];
            DWORD nameLength = 128;
            write_text("  ");
            if (LookupPrivilegeNameW(NULL, &privileges->Privileges[index].Luid,
                    name, &nameLength))
                write_wide(name, nameLength);
            else
                write_text("(unknown)");
            write_text(" attributes=0x");
            write_hex32(privileges->Privileges[index].Attributes);
            write_text("\r\n");
        }
    }

    HeapFree(GetProcessHeap(), 0, buffer);
}

void entry(void) {
    HANDLE token = NULL;
    log_file = CreateFileW(L"C:\\Users\\Public\\ieaxi_token_probe.txt",
        GENERIC_WRITE, FILE_SHARE_READ, NULL, CREATE_ALWAYS,
        FILE_ATTRIBUTE_NORMAL, NULL);
    line_u32("Pid=", GetCurrentProcessId());
    if (OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token)) {
        dump_token(token);
        CloseHandle(token);
    } else {
        line_u32("OpenProcessTokenError=", GetLastError());
    }
    if (log_file != INVALID_HANDLE_VALUE)
        CloseHandle(log_file);
    ExitProcess(0);
}
