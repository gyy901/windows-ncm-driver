#include "text_match.h"

#include <cassert>

int main()
{
    using beeone::ContainsCaseInsensitive;
    using beeone::JoinPropertyValue;

    assert(ContainsCaseInsensitive(L"BEEONE USB Network Device", L"beeone"));
    assert(ContainsCaseInsensitive(L"USB\\VID_1234&PID_5678", L"vid_1234"));
    assert(!ContainsCaseInsensitive(L"Generic USB Hub", L"BEEONE"));
    assert(ContainsCaseInsensitive(L"anything", L""));
    assert(JoinPropertyValue(L"one", L"two") == L"one; two");
    assert(JoinPropertyValue(L"", L"two") == L"two");

    return 0;
}

