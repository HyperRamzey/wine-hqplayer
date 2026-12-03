/*
 * qver — print what Wine's netapi32 reports from NetWkstaGetInfo level 102.
 *
 * HQPlayer 4 Pro gates startup on wki102_ver_major >= 10. Build:
 *
 *   x86_64-w64-mingw32-gcc -O2 -o qver.exe qver.c -lnetapi32
 *
 * Run under a prefix:
 *
 *   WINEPREFIX=... wine qver.exe
 */
#include <stdio.h>
#include <windows.h>
#include <lm.h>
#include <lmapibuf.h>

int main(void)
{
    LPWKSTA_INFO_102 info = NULL;
    NET_API_STATUS status = NetWkstaGetInfo(NULL, 102, (LPBYTE *)&info);
    if (status != NERR_Success) {
        printf("NetWkstaGetInfo status=%lu\n", (unsigned long)status);
        return 1;
    }
    printf("NetWkstaGetInfo status=0\n");
    printf("ver_major=%lu ver_minor=%lu\n",
           (unsigned long)info->wki102_ver_major,
           (unsigned long)info->wki102_ver_minor);
    NetApiBufferFree(info);
    return 0;
}
