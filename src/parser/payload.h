#pragma once

#include <string>
#include <string_view>

namespace qrious {

enum class PayloadKind {
    Link,
    OtpAuth,
    Wifi,
    Email,
    VCard,
    Text,
};

struct LinkData {
    std::string url;
    std::string scheme;     // "https" or "http"
    std::string host;       // e.g. "github.com"
    bool isSecure = false;
    bool hasUserInfo = false;
    bool isPunycode = false;
};

struct OtpAuthData {
    std::string uri;
    std::string type;       // "TOTP" or "HOTP"
    std::string issuer;
    std::string account;
    std::string secret;
    std::string algorithm = "SHA1";
    int digits = 6;
    int period = 30;
    long long counter = 0;
};

struct WifiData {
    std::string ssid;
    std::string security;   // e.g. "WPA", "WEP", "Open"
    std::string password;
    bool hidden = false;
};

struct EmailData {
    std::string address;
    std::string subject;
    std::string body;
};

struct VCardData {
    std::string fullName;
    std::string organization;
    std::string phone;
    std::string email;
    std::string url;
};

struct ParsedPayload {
    PayloadKind kind = PayloadKind::Text;
    std::string raw;
    std::string title;      // Primary heading shown on the card / chip; empty
                            // for a nameless contact or an empty payload
    std::string subtitle;   // Secondary line shown in multi-result lists

    LinkData link;
    OtpAuthData otp;
    WifiData wifi;
    EmailData email;
    VCardData vcard;
};

ParsedPayload parsePayload(std::string_view raw);
std::string percentDecode(std::string_view input);

} // namespace qrious
