#pragma once

#include <cwctype>
#include <string>
#include <string_view>

namespace beeone {

inline bool ContainsCaseInsensitive(std::wstring_view value, std::wstring_view query)
{
    if (query.empty()) {
        return true;
    }

    if (query.size() > value.size()) {
        return false;
    }

    for (size_t start = 0; start <= value.size() - query.size(); ++start) {
        bool matched = true;
        for (size_t offset = 0; offset < query.size(); ++offset) {
            if (std::towlower(value[start + offset]) != std::towlower(query[offset])) {
                matched = false;
                break;
            }
        }
        if (matched) {
            return true;
        }
    }

    return false;
}

inline std::wstring JoinPropertyValue(std::wstring_view first, std::wstring_view second)
{
    if (first.empty()) {
        return std::wstring(second);
    }
    if (second.empty()) {
        return std::wstring(first);
    }
    return std::wstring(first) + L"; " + std::wstring(second);
}

} // namespace beeone

