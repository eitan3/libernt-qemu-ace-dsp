/*
 * WIFI-2 test helper (overlay only, never in the branch): create a root-enumerated device
 * node for a hardware ID and install a driver package on it, so a miniport's DriverEntry
 * and Initialize run in a VM that has none of its hardware.
 *
 * usage: rootdev.exe <hardware-id> <inf-path>
 * Prints each step's result; exit 0 when the package was installed on the new node.
 * The sequence is the documented setupapi/newdev use: create a device information entry
 * with a generated instance, set its hardware ID, register it, then update the driver.
 */
#include <windows.h>
#include <setupapi.h>
#include <cfgmgr32.h>
#include <newdev.h>
#include <stdio.h>

static const GUID NetClassGuid = { 0x4d36e972, 0xe325, 0x11ce, { 0xbf, 0xc1, 0x08, 0x00, 0x2b, 0xe1, 0x03, 0x18 } };

int wmain(int argc, wchar_t **argv)
{
    HDEVINFO Devices;
    SP_DEVINFO_DATA Device;
    WCHAR InstanceId[MAX_DEVICE_ID_LEN];
    BOOL Reboot = FALSE;
    DWORD Error;

    if (argc != 3)
    {
        printf("usage: rootdev.exe <hardware-id> <inf-path>\n");
        return 2;
    }
    if (GetFileAttributesW(argv[2]) == INVALID_FILE_ATTRIBUTES)
    {
        printf("inf not found: %ls (error %lu)\n", argv[2], GetLastError());
        return 2;
    }

    Devices = SetupDiCreateDeviceInfoList(&NetClassGuid, NULL);
    if (Devices == INVALID_HANDLE_VALUE)
    {
        printf("SetupDiCreateDeviceInfoListW failed: %lu\n", GetLastError());
        return 1;
    }
    ZeroMemory(&Device, sizeof(Device));
    Device.cbSize = sizeof(Device);
    if (!SetupDiCreateDeviceInfoW(Devices, L"Net", &NetClassGuid, L"WIFI-2 test device", NULL, DICD_GENERATE_ID, &Device))
    {
        printf("SetupDiCreateDeviceInfoW failed: %lu\n", GetLastError());
        SetupDiDestroyDeviceInfoList(Devices);
        return 1;
    }
    if (!SetupDiSetDeviceRegistryPropertyW(Devices, &Device, SPDRP_HARDWAREID, (const BYTE *)argv[1], (DWORD)(wcslen(argv[1]) + 1) * sizeof(WCHAR)))
    {
        printf("SetupDiSetDeviceRegistryPropertyW failed: %lu\n", GetLastError());
        SetupDiDestroyDeviceInfoList(Devices);
        return 1;
    }
    if (!SetupDiCallClassInstaller(DIF_REGISTERDEVICE, Devices, &Device))
    {
        printf("DIF_REGISTERDEVICE failed: %lu\n", GetLastError());
        SetupDiDestroyDeviceInfoList(Devices);
        return 1;
    }
    if (SetupDiGetDeviceInstanceIdW(Devices, &Device, InstanceId, MAX_DEVICE_ID_LEN, NULL))
        printf("device node registered: %ls\n", InstanceId);
    SetupDiDestroyDeviceInfoList(Devices);

    if (!UpdateDriverForPlugAndPlayDevicesW(NULL, argv[1], argv[2], INSTALLFLAG_FORCE | INSTALLFLAG_NONINTERACTIVE, &Reboot))
    {
        Error = GetLastError();
        printf("UpdateDriverForPlugAndPlayDevicesW failed: %lu\n", Error);
        return 1;
    }
    printf("driver package installed on %ls (reboot %ls)\n", argv[1], Reboot ? L"requested" : L"not requested");
    return 0;
}
