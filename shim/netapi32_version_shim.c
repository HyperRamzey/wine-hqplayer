/*
 * Minimal native netapi32.dll for HQPlayer 4 Pro under Wine/Proton.
 *
 * HQPlayer's GetWin32Version() calls
 *     NetWkstaGetInfo(NULL, 102, &info)
 * and then refuses to start unless info->wki102_ver_major >= 10.
 *
 * Wine's builtin netapi32 fills those fields with GetVersionExW(), which is
 * subject to the Windows 8+ manifest version-lie and therefore reports 6.2 to
 * an unmanifested process such as HQPlayer4Pro.exe (verified with qver.exe:
 * ver_major=6 ver_minor=2). Native Windows reports the real NT version (10.x)
 * from this API, which is why the application works on Windows.
 *
 * This shim is loaded only for HQPlayer4Pro.exe through a per-application DLL
 * override (HKCU\Software\Wine\AppDefaults\HQPlayer4Pro.exe\DllOverrides), so
 * the rest of the prefix keeps Wine's stock netapi32.
 *
 * Exports cover every netapi32 function imported by any module that can be
 * loaded into the HQPlayer process (scanned with pefile over the Proton wine
 * x86_64-windows directory and the application directory):
 *   HQPlayer4Pro.exe : NetWkstaGetInfo, NetApiBufferFree
 *   Qt5Core.dll      : NetApiBufferFree, NetShareEnum
 *   msv1_0.dll       : NetApiBufferFree, NetWkstaUserGetInfo
 *
 * The durable source-level fix is patches/0001-netapi32-report-real-nt-version.patch
 * in this repository (RtlGetVersion in Wine's dlls/netapi32/netapi32.c).
 */

#include <windows.h>
#include <lm.h>
#include <lmapibuf.h>
#include <lmwksta.h>
#include <lmshare.h>
#include <string.h>

static const WCHAR domain_name[] = L"WORKGROUP";
static const WCHAR lan_root[] = L"c:\\lanman";
static const WCHAR empty_w[] = L"";

static void copy_wstr(WCHAR *dst, const WCHAR *src, SIZE_T cch)
{
    memcpy(dst, src, cch * sizeof(WCHAR));
}

NET_API_STATUS WINAPI NetApiBufferAllocate(DWORD len, LPVOID *buffer)
{
    if (!buffer) return ERROR_INVALID_PARAMETER;
    *buffer = LocalAlloc(LMEM_FIXED, len);
    return *buffer ? NERR_Success : ERROR_NOT_ENOUGH_MEMORY;
}

NET_API_STATUS WINAPI NetApiBufferFree(LPVOID buffer)
{
    LocalFree(buffer);
    return NERR_Success;
}

NET_API_STATUS WINAPI NetWkstaGetInfo(LMSTR servername, DWORD level, LPBYTE *bufptr)
{
    WCHAR computer[MAX_COMPUTERNAME_LENGTH + 1];
    DWORD computer_len = MAX_COMPUTERNAME_LENGTH + 1;
    SIZE_T struct_size, strings_offset, total_size;
    WCHAR *cursor;
    LPBYTE buffer;

    if (!bufptr) return ERROR_INVALID_PARAMETER;
    *bufptr = NULL;
    if (servername && *servername) return ERROR_NOT_SUPPORTED;

    switch (level)
    {
    case 100: struct_size = sizeof(WKSTA_INFO_100); break;
    case 101: struct_size = sizeof(WKSTA_INFO_101); break;
    case 102: struct_size = sizeof(WKSTA_INFO_102); break;
    default: return ERROR_INVALID_LEVEL;
    }

    if (!GetComputerNameW(computer, &computer_len)) return GetLastError();

    strings_offset = (struct_size + sizeof(WCHAR) - 1) & ~(sizeof(WCHAR) - 1);
    total_size = strings_offset + (computer_len + 1 + ARRAYSIZE(domain_name) + ARRAYSIZE(lan_root)) * sizeof(WCHAR);

    buffer = LocalAlloc(LPTR, total_size);
    if (!buffer) return ERROR_NOT_ENOUGH_MEMORY;
    cursor = (WCHAR *)(buffer + strings_offset);

    switch (level)
    {
    case 100:
    {
        WKSTA_INFO_100 *info = (WKSTA_INFO_100 *)buffer;
        info->wki100_platform_id = PLATFORM_ID_NT;
        info->wki100_computername = cursor;
        copy_wstr(cursor, computer, computer_len + 1);
        cursor += computer_len + 1;
        info->wki100_langroup = cursor;
        copy_wstr(cursor, domain_name, ARRAYSIZE(domain_name));
        info->wki100_ver_major = 10;
        info->wki100_ver_minor = 0;
        break;
    }
    case 101:
    {
        WKSTA_INFO_101 *info = (WKSTA_INFO_101 *)buffer;
        info->wki101_platform_id = PLATFORM_ID_NT;
        info->wki101_computername = cursor;
        copy_wstr(cursor, computer, computer_len + 1);
        cursor += computer_len + 1;
        info->wki101_langroup = cursor;
        copy_wstr(cursor, domain_name, ARRAYSIZE(domain_name));
        cursor += ARRAYSIZE(domain_name);
        info->wki101_ver_major = 10;
        info->wki101_ver_minor = 0;
        info->wki101_lanroot = cursor;
        copy_wstr(cursor, lan_root, ARRAYSIZE(lan_root));
        break;
    }
    case 102:
    {
        WKSTA_INFO_102 *info = (WKSTA_INFO_102 *)buffer;
        info->wki102_platform_id = PLATFORM_ID_NT;
        info->wki102_computername = cursor;
        copy_wstr(cursor, computer, computer_len + 1);
        cursor += computer_len + 1;
        info->wki102_langroup = cursor;
        copy_wstr(cursor, domain_name, ARRAYSIZE(domain_name));
        cursor += ARRAYSIZE(domain_name);
        info->wki102_ver_major = 10;
        info->wki102_ver_minor = 0;
        info->wki102_lanroot = cursor;
        copy_wstr(cursor, lan_root, ARRAYSIZE(lan_root));
        info->wki102_logged_on_users = 1;
        break;
    }
    }

    *bufptr = buffer;
    return NERR_Success;
}

NET_API_STATUS WINAPI NetWkstaUserGetInfo(LMSTR servername, DWORD level, LPBYTE *bufptr)
{
    WCHAR user[UNLEN + 1];
    WCHAR computer[MAX_COMPUTERNAME_LENGTH + 1];
    DWORD user_len = UNLEN + 1, computer_len = MAX_COMPUTERNAME_LENGTH + 1;
    SIZE_T strings_offset, total_size;
    WCHAR *cursor;
    LPBYTE buffer;

    if (!bufptr) return ERROR_INVALID_PARAMETER;
    *bufptr = NULL;
    if (servername && *servername) return ERROR_NOT_SUPPORTED;
    if (level != 1) return ERROR_INVALID_LEVEL;

    if (!GetUserNameW(user, &user_len)) return GetLastError();
    if (!GetComputerNameW(computer, &computer_len)) return GetLastError();

    strings_offset = (sizeof(WKSTA_USER_INFO_1) + sizeof(WCHAR) - 1) & ~(sizeof(WCHAR) - 1);
    total_size = strings_offset + (user_len + 1 + ARRAYSIZE(domain_name) + 1 +
                                   computer_len + 1) * sizeof(WCHAR);

    buffer = LocalAlloc(LPTR, total_size);
    if (!buffer) return ERROR_NOT_ENOUGH_MEMORY;
    cursor = (WCHAR *)(buffer + strings_offset);

    {
        WKSTA_USER_INFO_1 *info = (WKSTA_USER_INFO_1 *)buffer;
        info->wkui1_username = cursor;
        copy_wstr(cursor, user, user_len + 1);
        cursor += user_len + 1;
        info->wkui1_logon_domain = cursor;
        copy_wstr(cursor, domain_name, ARRAYSIZE(domain_name));
        cursor += ARRAYSIZE(domain_name);
        info->wkui1_oth_domains = cursor;
        copy_wstr(cursor, empty_w, 1);
        cursor += 1;
        info->wkui1_logon_server = cursor;
        copy_wstr(cursor, computer, computer_len + 1);
    }

    *bufptr = buffer;
    return NERR_Success;
}

NET_API_STATUS WINAPI NetShareEnum(LMSTR servername, DWORD level, LPBYTE *bufptr,
                                   DWORD buflen, LPDWORD entriesread,
                                   LPDWORD totalentries, LPDWORD resume_handle)
{
    (void)servername;
    (void)level;
    (void)buflen;
    if (entriesread) *entriesread = 0;
    if (totalentries) *totalentries = 0;
    if (resume_handle) *resume_handle = 0;
    if (bufptr) *bufptr = NULL;
    return NERR_Success;
}
