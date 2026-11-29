/* ihvcmd.c -- the fixture's IHV vendor command and devnode from the console:
 *   ihvcmd.exe on|off     puts the virtual Wi-Fi's hidden BSS on the air or off it (the apitest's
 *                          SetHiddenBss, vwifi.c: { 'V', 0x01, 0/1 } through WlanIhvControl) and
 *                          prints the reply;
 *   ihvcmd.exe devnode    creates the virtual Wi-Fi's root devnode ROOT\VWIFI as the apitest's
 *                          InstallVwifi does (vwifi.c), without removing it. */
#include <windows.h>
#include <wlanapi.h>
#include <setupapi.h>
#include <newdev.h>
#include <stdio.h>

#define VWIFI_IHV_MAGIC          'V'
#define VWIFI_IHV_CMD_HIDDEN_BSS 0x01

static const GUID NetClass = {0x4d36e972, 0xe325, 0x11ce, {0xbf, 0xc1, 0x08, 0x00, 0x2b, 0xe1, 0x03, 0x18}};
static const WCHAR VwifiHardwareIds[] = L"ROOT\\VWIFI\0";

static int Devnode(void)
{
    WCHAR InfPath[MAX_PATH];
    SP_DEVINFO_DATA Device;
    HDEVINFO Devices;
    BOOL Reboot = FALSE;
    UINT Length;

    Length = GetWindowsDirectoryW(InfPath, MAX_PATH);
    if (Length == 0 || Length + wcslen(L"\\inf\\netvwifi.inf") >= MAX_PATH)
    {
        printf("Cannot build the vwifi INF path\n");
        return 1;
    }
    wcscat(InfPath, L"\\inf\\netvwifi.inf");
    if (GetFileAttributesW(InfPath) == INVALID_FILE_ATTRIBUTES)
    {
        printf("%ls is not installed\n", InfPath);
        return 1;
    }
    Devices = SetupDiCreateDeviceInfoList(&NetClass, NULL);
    printf("SetupDiCreateDeviceInfoList: %s (%lu)\n", Devices == INVALID_HANDLE_VALUE ? "failed" : "ok", GetLastError());
    if (Devices == INVALID_HANDLE_VALUE)
        return 1;
    ZeroMemory(&Device, sizeof(Device));
    Device.cbSize = sizeof(Device);
    if (!SetupDiCreateDeviceInfoW(Devices, L"Net", &NetClass, L"LiberNT virtual Wi-Fi test adapter",
                                  NULL, DICD_GENERATE_ID, &Device) ||
        !SetupDiSetDeviceRegistryPropertyW(Devices, &Device, SPDRP_HARDWAREID,
                                           (const BYTE *)VwifiHardwareIds, sizeof(VwifiHardwareIds)))
    {
        printf("Creating the vwifi devnode failed: %lu\n", GetLastError());
        SetupDiDestroyDeviceInfoList(Devices);
        return 1;
    }
    if (!SetupDiCallClassInstaller(DIF_REGISTERDEVICE, Devices, &Device))
    {
        printf("Registering the vwifi devnode failed: %lu\n", GetLastError());
        SetupDiCallClassInstaller(DIF_REMOVE, Devices, &Device);
        SetupDiDestroyDeviceInfoList(Devices);
        return 1;
    }
    printf("devnode registered; driver: %ls\n", (const wchar_t *)InfPath);
    if (!UpdateDriverForPlugAndPlayDevicesW(NULL, VwifiHardwareIds, InfPath,
                                            INSTALLFLAG_FORCE | INSTALLFLAG_NONINTERACTIVE, &Reboot))
    {
        printf("Installing vwifi failed: %lu\n", GetLastError());
        SetupDiCallClassInstaller(DIF_REMOVE, Devices, &Device);
        SetupDiDestroyDeviceInfoList(Devices);
        return 1;
    }
    printf("vwifi installed (reboot %ls)\n", Reboot ? L"asked" : L"not asked");
    SetupDiDestroyDeviceInfoList(Devices);
    return 0;
}

int main(int argc, char **argv)
{
    PWLAN_INTERFACE_INFO_LIST Interfaces = NULL;
    BYTE Command[3] = { VWIFI_IHV_MAGIC, VWIFI_IHV_CMD_HIDDEN_BSS, 0 };
    BYTE Reply[3] = { 0 };
    DWORD Version = 0, Returned = 0, Error;
    HANDLE Client = NULL;

    if (argc < 2)
    {
        printf("usage: ihvcmd <on|off|devnode>\n");
        return 2;
    }
    if (argv[1][0] == 'd')
        return Devnode();
    Command[2] = (argv[1][0] == 'o' && argv[1][1] == 'n') ? 1 : 0;
    Error = WlanOpenHandle(2, NULL, &Version, &Client);
    if (Error != ERROR_SUCCESS)
    {
        printf("WlanOpenHandle failed: %lu\n", Error);
        return 1;
    }
    Error = WlanEnumInterfaces(Client, NULL, &Interfaces);
    if (Error != ERROR_SUCCESS || !Interfaces || !Interfaces->dwNumberOfItems)
    {
        printf("WlanEnumInterfaces failed: %lu (%lu interfaces)\n", Error,
               Interfaces ? Interfaces->dwNumberOfItems : 0);
        WlanCloseHandle(Client, NULL);
        return 1;
    }
    Error = WlanIhvControl(Client, &Interfaces->InterfaceInfo[0].InterfaceGuid, wlan_ihv_control_type_driver,
                           sizeof(Command), Command, sizeof(Reply), Reply, &Returned);
    printf("IHV command %c 0x%02x %u -> error %lu, returned %lu, reply %c 0x%02x %u\n",
           Command[0], Command[1], Command[2], Error, Returned,
           Returned > 0 ? Reply[0] : '?', Returned > 1 ? Reply[1] : 0, Returned > 2 ? Reply[2] : 0);
    WlanFreeMemory(Interfaces);
    WlanCloseHandle(Client, NULL);
    return Error == ERROR_SUCCESS && Returned == 3 && Reply[2] == Command[2] ? 0 : 1;
}
