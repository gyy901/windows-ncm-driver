#ifndef UNICODE
#define UNICODE
#endif
#ifndef _UNICODE
#define _UNICODE
#endif
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <cfgmgr32.h>
#include <initguid.h>
#include <devpkey.h>
#include <setupapi.h>

#include "text_match.h"

#include <algorithm>
#include <iostream>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

#pragma comment(lib, "cfgmgr32.lib")
#pragma comment(lib, "setupapi.lib")

namespace {

using beeone::ContainsCaseInsensitive;
using beeone::JoinPropertyValue;

struct ParentNode {
    std::wstring instance_id;
    std::wstring description;
    std::wstring enumerator;
    std::wstring location;
};

struct DeviceInfo {
    std::wstring instance_id;
    std::wstring description;
    std::wstring friendly_name;
    std::wstring bus_reported_description;
    std::wstring manufacturer;
    std::wstring class_name;
    std::wstring enumerator;
    std::wstring service;
    std::wstring location;
    std::wstring location_paths;
    std::wstring hardware_ids;
    std::wstring compatible_ids;
    std::vector<ParentNode> parents;
    bool usb_connected = false;
};

std::wstring MultiStringToText(const BYTE* bytes, DWORD byte_count)
{
    if (bytes == nullptr || byte_count < sizeof(wchar_t)) {
        return {};
    }

    const auto* values = reinterpret_cast<const wchar_t*>(bytes);
    const size_t value_count = byte_count / sizeof(wchar_t);
    std::wstring result;
    size_t offset = 0;

    while (offset < value_count && values[offset] != L'\0') {
        const size_t start = offset;
        while (offset < value_count && values[offset] != L'\0') {
            ++offset;
        }
        if (!result.empty()) {
            result += L"; ";
        }
        result.append(values + start, offset - start);
        ++offset;
    }

    return result;
}

std::wstring GetRegistryProperty(
    HDEVINFO device_info_set,
    SP_DEVINFO_DATA& device_data,
    DWORD property)
{
    DWORD property_type = 0;
    DWORD byte_count = 0;
    SetupDiGetDeviceRegistryPropertyW(
        device_info_set,
        &device_data,
        property,
        &property_type,
        nullptr,
        0,
        &byte_count);

    if (GetLastError() != ERROR_INSUFFICIENT_BUFFER || byte_count == 0) {
        return {};
    }

    std::vector<BYTE> buffer(byte_count + sizeof(wchar_t), 0);
    if (!SetupDiGetDeviceRegistryPropertyW(
            device_info_set,
            &device_data,
            property,
            &property_type,
            buffer.data(),
            static_cast<DWORD>(buffer.size()),
            &byte_count)) {
        return {};
    }

    if (property_type != REG_SZ && property_type != REG_EXPAND_SZ &&
        property_type != REG_MULTI_SZ) {
        return {};
    }

    return MultiStringToText(buffer.data(), byte_count);
}

std::wstring GetDeviceProperty(
    HDEVINFO device_info_set,
    SP_DEVINFO_DATA& device_data,
    const DEVPROPKEY& key)
{
    DEVPROPTYPE property_type = 0;
    ULONG byte_count = 0;
    SetupDiGetDevicePropertyW(
        device_info_set,
        &device_data,
        &key,
        &property_type,
        nullptr,
        0,
        &byte_count,
        0);

    if (GetLastError() != ERROR_INSUFFICIENT_BUFFER || byte_count == 0) {
        return {};
    }

    std::vector<BYTE> buffer(byte_count + sizeof(wchar_t), 0);
    if (!SetupDiGetDevicePropertyW(
            device_info_set,
            &device_data,
            &key,
            &property_type,
            buffer.data(),
            static_cast<DWORD>(buffer.size()),
            &byte_count,
            0)) {
        return {};
    }

    if (property_type != DEVPROP_TYPE_STRING &&
        property_type != DEVPROP_TYPE_STRING_LIST) {
        return {};
    }

    return MultiStringToText(buffer.data(), byte_count);
}

std::wstring GetDevNodeProperty(DEVINST devinst, const DEVPROPKEY& key)
{
    DEVPROPTYPE property_type = 0;
    ULONG byte_count = 0;
    CONFIGRET result = CM_Get_DevNode_PropertyW(
        devinst,
        &key,
        &property_type,
        nullptr,
        &byte_count,
        0);

    if (result != CR_BUFFER_SMALL || byte_count == 0) {
        return {};
    }

    std::vector<BYTE> buffer(byte_count + sizeof(wchar_t), 0);
    result = CM_Get_DevNode_PropertyW(
        devinst,
        &key,
        &property_type,
        buffer.data(),
        &byte_count,
        0);
    if (result != CR_SUCCESS) {
        return {};
    }

    if (property_type != DEVPROP_TYPE_STRING &&
        property_type != DEVPROP_TYPE_STRING_LIST) {
        return {};
    }

    return MultiStringToText(buffer.data(), byte_count);
}

std::wstring GetInstanceId(HDEVINFO device_info_set, SP_DEVINFO_DATA& device_data)
{
    DWORD character_count = 0;
    SetupDiGetDeviceInstanceIdW(
        device_info_set,
        &device_data,
        nullptr,
        0,
        &character_count);
    if (GetLastError() != ERROR_INSUFFICIENT_BUFFER || character_count == 0) {
        return {};
    }

    std::vector<wchar_t> buffer(character_count + 1, L'\0');
    if (!SetupDiGetDeviceInstanceIdW(
            device_info_set,
            &device_data,
            buffer.data(),
            static_cast<DWORD>(buffer.size()),
            &character_count)) {
        return {};
    }
    return std::wstring(buffer.data());
}

std::wstring GetDevNodeId(DEVINST devinst)
{
    ULONG character_count = 0;
    if (CM_Get_Device_ID_Size(&character_count, devinst, 0) != CR_SUCCESS) {
        return {};
    }

    std::vector<wchar_t> buffer(character_count + 1, L'\0');
    if (CM_Get_Device_IDW(devinst, buffer.data(), static_cast<ULONG>(buffer.size()), 0) !=
        CR_SUCCESS) {
        return {};
    }
    return std::wstring(buffer.data());
}

ParentNode ReadParentNode(DEVINST devinst)
{
    ParentNode node;
    node.instance_id = GetDevNodeId(devinst);
    node.description = GetDevNodeProperty(devinst, DEVPKEY_Device_BusReportedDeviceDesc);
    node.description = JoinPropertyValue(
        node.description,
        GetDevNodeProperty(devinst, DEVPKEY_Device_DeviceDesc));
    node.description = JoinPropertyValue(
        node.description,
        GetDevNodeProperty(devinst, DEVPKEY_Device_FriendlyName));
    node.enumerator = GetDevNodeProperty(devinst, DEVPKEY_Device_EnumeratorName);
    node.location = GetDevNodeProperty(devinst, DEVPKEY_Device_LocationInfo);
    return node;
}

void ReadParentChain(DEVINST starting_node, std::vector<ParentNode>& parents)
{
    DEVINST current = starting_node;
    constexpr size_t max_parent_depth = 64;

    for (size_t depth = 0; depth < max_parent_depth; ++depth) {
        DEVINST parent = 0;
        if (CM_Get_Parent(&parent, current, 0) != CR_SUCCESS) {
            break;
        }

        ParentNode node = ReadParentNode(parent);
        if (node.instance_id.empty()) {
            break;
        }
        parents.push_back(std::move(node));
        current = parent;
    }
}

bool IsUsbNode(std::wstring_view instance_id, std::wstring_view enumerator)
{
    return ContainsCaseInsensitive(instance_id, L"USB\\") ||
           ContainsCaseInsensitive(instance_id, L"USBSTOR\\") ||
           ContainsCaseInsensitive(enumerator, L"USB");
}

bool HasUsbParent(const DeviceInfo& device)
{
    if (IsUsbNode(device.instance_id, device.enumerator)) {
        return true;
    }

    return std::any_of(
        device.parents.begin(),
        device.parents.end(),
        [](const ParentNode& parent) {
            return IsUsbNode(parent.instance_id, parent.enumerator);
        });
}

DeviceInfo ReadDeviceInfo(HDEVINFO device_info_set, SP_DEVINFO_DATA& device_data)
{
    DeviceInfo device;
    device.instance_id = GetInstanceId(device_info_set, device_data);
    device.description = GetRegistryProperty(device_info_set, device_data, SPDRP_DEVICEDESC);
    device.friendly_name = GetRegistryProperty(device_info_set, device_data, SPDRP_FRIENDLYNAME);
    device.bus_reported_description = GetDeviceProperty(
        device_info_set,
        device_data,
        DEVPKEY_Device_BusReportedDeviceDesc);
    device.manufacturer = GetRegistryProperty(device_info_set, device_data, SPDRP_MFG);
    device.class_name = GetRegistryProperty(device_info_set, device_data, SPDRP_CLASS);
    device.enumerator = GetRegistryProperty(device_info_set, device_data, SPDRP_ENUMERATOR_NAME);
    device.service = GetRegistryProperty(device_info_set, device_data, SPDRP_SERVICE);
    device.location = GetRegistryProperty(device_info_set, device_data, SPDRP_LOCATION_INFORMATION);
    device.location_paths = GetDeviceProperty(device_info_set, device_data, DEVPKEY_Device_LocationPaths);
    device.hardware_ids = GetRegistryProperty(device_info_set, device_data, SPDRP_HARDWAREID);
    device.compatible_ids = GetRegistryProperty(device_info_set, device_data, SPDRP_COMPATIBLEIDS);

    if (device.bus_reported_description.empty()) {
        device.bus_reported_description = GetDevNodeProperty(
            device_data.DevInst,
            DEVPKEY_Device_BusReportedDeviceDesc);
    }

    ReadParentChain(device_data.DevInst, device.parents);
    device.usb_connected = HasUsbParent(device);
    return device;
}

bool Matches(const DeviceInfo& device, std::wstring_view query)
{
    const std::wstring all_properties =
        JoinPropertyValue(device.description, device.friendly_name) + L"; " +
        JoinPropertyValue(device.bus_reported_description, device.manufacturer) + L"; " +
        JoinPropertyValue(device.hardware_ids, device.compatible_ids) + L"; " +
        device.instance_id;
    return ContainsCaseInsensitive(all_properties, query);
}

bool EnumerateDevices(
    std::wstring_view query,
    bool include_all,
    bool verbose,
    std::vector<DeviceInfo>& devices,
    std::wstring& error_message)
{
    HDEVINFO device_info_set = SetupDiGetClassDevsW(
        nullptr,
        nullptr,
        nullptr,
        DIGCF_ALLCLASSES | DIGCF_PRESENT);
    if (device_info_set == INVALID_HANDLE_VALUE) {
        error_message = L"SetupDiGetClassDevsW failed with Win32 error " +
                        std::to_wstring(GetLastError());
        return false;
    }

    size_t enumerated_count = 0;
    for (DWORD index = 0;; ++index) {
        SP_DEVINFO_DATA device_data{};
        device_data.cbSize = sizeof(device_data);
        if (!SetupDiEnumDeviceInfo(device_info_set, index, &device_data)) {
            const DWORD last_error = GetLastError();
            if (last_error == ERROR_NO_MORE_ITEMS) {
                break;
            }
            error_message = L"SetupDiEnumDeviceInfo failed with Win32 error " +
                            std::to_wstring(last_error);
            SetupDiDestroyDeviceInfoList(device_info_set);
            return false;
        }

        DeviceInfo device = ReadDeviceInfo(device_info_set, device_data);
        ++enumerated_count;
        const bool matches = Matches(device, query);
        if (verbose && matches) {
            std::cerr << "[debug] matched present PnP device at index " << index << '\n';
        }
        if (include_all || matches) {
            devices.push_back(std::move(device));
        }
    }

    SetupDiDestroyDeviceInfoList(device_info_set);
    if (verbose) {
        std::cerr << "[debug] enumerated " << enumerated_count
                  << " present PnP devices; selected " << devices.size() << '\n';
    }
    return true;
}

std::string ToUtf8(const std::wstring& value)
{
    if (value.empty()) {
        return {};
    }

    const int input_length = static_cast<int>(value.size());
    int output_length = WideCharToMultiByte(
        CP_UTF8,
        WC_ERR_INVALID_CHARS,
        value.data(),
        input_length,
        nullptr,
        0,
        nullptr,
        nullptr);
    if (output_length == 0) {
        output_length = WideCharToMultiByte(
            CP_UTF8,
            0,
            value.data(),
            input_length,
            nullptr,
            0,
            nullptr,
            nullptr);
    }
    if (output_length == 0) {
        return {};
    }

    std::string result(static_cast<size_t>(output_length), '\0');
    WideCharToMultiByte(
        CP_UTF8,
        0,
        value.data(),
        input_length,
        result.data(),
        output_length,
        nullptr,
        nullptr);
    return result;
}

std::string JsonString(const std::wstring& value)
{
    const std::string utf8 = ToUtf8(value);
    std::string result = "\"";
    constexpr char hex[] = "0123456789abcdef";

    for (const unsigned char byte : utf8) {
        switch (byte) {
        case '"': result += "\\\""; break;
        case '\\': result += "\\\\"; break;
        case '\b': result += "\\b"; break;
        case '\f': result += "\\f"; break;
        case '\n': result += "\\n"; break;
        case '\r': result += "\\r"; break;
        case '\t': result += "\\t"; break;
        default:
            if (byte < 0x20) {
                result += "\\u00";
                result += hex[(byte >> 4) & 0x0f];
                result += hex[byte & 0x0f];
            } else {
                result += static_cast<char>(byte);
            }
            break;
        }
    }

    result += '"';
    return result;
}

void PrintJson(std::wstring_view query, const std::vector<DeviceInfo>& devices)
{
    const bool usb_connected = std::any_of(
        devices.begin(),
        devices.end(),
        [](const DeviceInfo& device) { return device.usb_connected; });

    std::cout << "{\"query\":" << JsonString(std::wstring(query))
              << ",\"found\":" << (devices.empty() ? "false" : "true")
              << ",\"usb_connected\":" << (usb_connected ? "true" : "false")
              << ",\"devices\":[";

    for (size_t index = 0; index < devices.size(); ++index) {
        if (index != 0) {
            std::cout << ',';
        }
        const DeviceInfo& device = devices[index];
        std::cout << "{\"instance_id\":" << JsonString(device.instance_id)
                  << ",\"description\":" << JsonString(device.description)
                  << ",\"friendly_name\":" << JsonString(device.friendly_name)
                  << ",\"bus_reported_description\":" << JsonString(device.bus_reported_description)
                  << ",\"manufacturer\":" << JsonString(device.manufacturer)
                  << ",\"class\":" << JsonString(device.class_name)
                  << ",\"enumerator\":" << JsonString(device.enumerator)
                  << ",\"service\":" << JsonString(device.service)
                  << ",\"location\":" << JsonString(device.location)
                  << ",\"location_paths\":" << JsonString(device.location_paths)
                  << ",\"hardware_ids\":" << JsonString(device.hardware_ids)
                  << ",\"compatible_ids\":" << JsonString(device.compatible_ids)
                  << ",\"usb_connected\":" << (device.usb_connected ? "true" : "false")
                  << ",\"parents\":[";

        for (size_t parent_index = 0; parent_index < device.parents.size(); ++parent_index) {
            if (parent_index != 0) {
                std::cout << ',';
            }
            const ParentNode& parent = device.parents[parent_index];
            std::cout << "{\"instance_id\":" << JsonString(parent.instance_id)
                      << ",\"description\":" << JsonString(parent.description)
                      << ",\"enumerator\":" << JsonString(parent.enumerator)
                      << ",\"location\":" << JsonString(parent.location) << '}';
        }
        std::cout << "]}";
    }

    std::cout << "]}\n";
}

void PrintText(std::wstring_view query, const std::vector<DeviceInfo>& devices)
{
    const bool usb_connected = std::any_of(
        devices.begin(),
        devices.end(),
        [](const DeviceInfo& device) { return device.usb_connected; });

    std::cout << "BEEONE device probe\n"
              << "  Query: " << ToUtf8(std::wstring(query)) << "\n"
              << "  Matching devices: " << devices.size() << "\n"
              << "  USB connected: " << (usb_connected ? "yes" : "no") << "\n";

    for (size_t index = 0; index < devices.size(); ++index) {
        const DeviceInfo& device = devices[index];
        std::cout << "\nDevice " << (index + 1) << "\n"
                  << "  Description: " << ToUtf8(device.description) << "\n"
                  << "  Friendly name: " << ToUtf8(device.friendly_name) << "\n"
                  << "  Bus reported name: " << ToUtf8(device.bus_reported_description) << "\n"
                  << "  Manufacturer: " << ToUtf8(device.manufacturer) << "\n"
                  << "  Class: " << ToUtf8(device.class_name) << "\n"
                  << "  Enumerator: " << ToUtf8(device.enumerator) << "\n"
                  << "  Service: " << ToUtf8(device.service) << "\n"
                  << "  Location: " << ToUtf8(device.location) << "\n"
                  << "  Location paths: " << ToUtf8(device.location_paths) << "\n"
                  << "  Hardware IDs: " << ToUtf8(device.hardware_ids) << "\n"
                  << "  Compatible IDs: " << ToUtf8(device.compatible_ids) << "\n"
                  << "  Instance ID: " << ToUtf8(device.instance_id) << "\n"
                  << "  Connection: " << (device.usb_connected ? "USB" : "not confirmed as USB")
                  << "\n"
                  << "  Parent chain:\n";

        if (device.parents.empty()) {
            std::cout << "    (unavailable)\n";
        } else {
            for (const ParentNode& parent : device.parents) {
                std::cout << "    - " << ToUtf8(parent.instance_id);
                if (!parent.description.empty()) {
                    std::cout << " | " << ToUtf8(parent.description);
                }
                if (!parent.enumerator.empty()) {
                    std::cout << " | enumerator=" << ToUtf8(parent.enumerator);
                }
                if (!parent.location.empty()) {
                    std::cout << " | location=" << ToUtf8(parent.location);
                }
                std::cout << '\n';
            }
        }
    }
}

void PrintUsage()
{
    std::cout <<
        "Usage: beeone-detector.exe [--name <text>] [--json] [--all]\n"
        "\n"
        "Options:\n"
        "  --name <text>  Case-insensitive text to find in PnP properties (default: BEEONE)\n"
        "  --json         Write one JSON document to stdout\n"
        "  --all          List all present PnP devices instead of filtering by name\n"
        "  --verbose      Write enumeration diagnostics to stderr\n"
        "  --help         Show this help\n";
}

} // namespace

int wmain(int argc, wchar_t* argv[])
{
    SetConsoleOutputCP(CP_UTF8);

    std::wstring query = L"BEEONE";
    bool json_output = false;
    bool include_all = false;
    bool verbose = false;

    for (int index = 1; index < argc; ++index) {
        const std::wstring argument = argv[index];
        if (argument == L"--help" || argument == L"-h") {
            PrintUsage();
            return 0;
        }
        if (argument == L"--json") {
            json_output = true;
            continue;
        }
        if (argument == L"--all") {
            include_all = true;
            continue;
        }
        if (argument == L"--verbose") {
            verbose = true;
            continue;
        }
        if (argument == L"--name") {
            if (index + 1 >= argc || std::wstring(argv[index + 1]).empty()) {
                std::cerr << "--name requires a non-empty value\n";
                return 2;
            }
            query = argv[++index];
            continue;
        }

        std::cerr << "Unknown argument: " << ToUtf8(argument) << "\n";
        PrintUsage();
        return 2;
    }

    std::vector<DeviceInfo> devices;
    std::wstring error_message;
    if (!EnumerateDevices(query, include_all, verbose, devices, error_message)) {
        std::cerr << ToUtf8(error_message) << '\n';
        return 2;
    }

    if (json_output) {
        PrintJson(query, devices);
    } else {
        PrintText(query, devices);
    }

    if (include_all) {
        return 0;
    }

    const bool usb_connected = std::any_of(
        devices.begin(),
        devices.end(),
        [](const DeviceInfo& device) { return device.usb_connected; });
    return usb_connected ? 0 : 1;
}

