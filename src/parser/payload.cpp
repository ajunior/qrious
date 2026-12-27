#include "parser/payload.h"

#include <algorithm>
#include <cctype>
#include <charconv>
#include <sstream>
#include <vector>

namespace qrious {

namespace {

std::string toLower(std::string_view sv)
{
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv)
        out.push_back(static_cast<char>(std::tolower(c)));
    return out;
}

std::string toUpper(std::string_view sv)
{
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv)
        out.push_back(static_cast<char>(std::toupper(c)));
    return out;
}

std::string_view trim(std::string_view sv)
{
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.front())))
        sv.remove_prefix(1);
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.back())))
        sv.remove_suffix(1);
    return sv;
}

bool startsWithIgnoreCase(std::string_view str, std::string_view prefix)
{
    if (str.size() < prefix.size())
        return false;
    for (std::size_t i = 0; i < prefix.size(); ++i) {
        if (std::tolower(static_cast<unsigned char>(str[i])) !=
            std::tolower(static_cast<unsigned char>(prefix[i]))) {
            return false;
        }
    }
    return true;
}

int hexValue(char c)
{
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return 10 + (c - 'a');
    if (c >= 'A' && c <= 'F') return 10 + (c - 'A');
    return -1;
}

std::vector<std::pair<std::string, std::string>> parseQuery(std::string_view query)
{
    std::vector<std::pair<std::string, std::string>> params;
    while (!query.empty()) {
        const auto amp = query.find('&');
        const auto part = (amp == std::string_view::npos) ? query : query.substr(0, amp);
        if (!part.empty()) {
            const auto eq = part.find('=');
            if (eq == std::string_view::npos) {
                params.emplace_back(percentDecode(part), std::string{});
            } else {
                params.emplace_back(percentDecode(part.substr(0, eq)),
                                    percentDecode(part.substr(eq + 1)));
            }
        }
        if (amp == std::string_view::npos)
            break;
        query.remove_prefix(amp + 1);
    }
    return params;
}

bool parseInt(std::string_view sv, int &out)
{
    if (sv.empty())
        return false;
    int value = 0;
    const auto [ptr, ec] = std::from_chars(sv.data(), sv.data() + sv.size(), value);
    if (ec != std::errc{} || ptr != sv.data() + sv.size())
        return false;
    out = value;
    return true;
}

bool parseLongLong(std::string_view sv, long long &out)
{
    if (sv.empty())
        return false;
    long long value = 0;
    const auto [ptr, ec] = std::from_chars(sv.data(), sv.data() + sv.size(), value);
    if (ec != std::errc{} || ptr != sv.data() + sv.size())
        return false;
    out = value;
    return true;
}

std::string firstLinePreview(std::string_view sv, std::size_t maxLen = 64)
{
    sv = trim(sv);
    const auto nl = sv.find_first_of("\r\n");
    if (nl != std::string_view::npos)
        sv = trim(sv.substr(0, nl));
    if (sv.size() <= maxLen)
        return std::string(sv);
    return std::string(sv.substr(0, maxLen - 3)) + "...";
}

bool parseLink(std::string_view trimmed, ParsedPayload &result)
{
    const bool isHttps = startsWithIgnoreCase(trimmed, "https://");
    const bool isHttp = !isHttps && startsWithIgnoreCase(trimmed, "http://");
    if (!isHttps && !isHttp)
        return false;

    const std::size_t schemeEnd = isHttps ? 8 : 7;
    const auto rest = trimmed.substr(schemeEnd);
    // Browsers treat '\\' like '/', so it ends the host too: otherwise
    // "https://evil.com\\@bank.com" would show bank.com and open evil.com.
    const auto pathStart = rest.find_first_of("/?#\\");
    const auto authority = (pathStart == std::string_view::npos) ? rest : rest.substr(0, pathStart);
    if (authority.empty())
        return false;

    auto hostPort = authority;
    bool hasUserInfo = false;
    const auto atPos = authority.rfind('@');
    if (atPos != std::string_view::npos) {
        hasUserInfo = true;
        hostPort = authority.substr(atPos + 1);
    }
    if (hostPort.empty())
        return false;

    std::string_view host = hostPort;
    if (hostPort.front() == '[') {
        // IPv6 literal [::1]:8080
        const auto closeBracket = hostPort.find(']');
        if (closeBracket != std::string_view::npos)
            host = hostPort.substr(0, closeBracket + 1);
    } else {
        const auto colon = hostPort.find(':');
        if (colon != std::string_view::npos)
            host = hostPort.substr(0, colon);
    }
    if (host.empty())
        return false;

    const std::string lowerHost = toLower(host);
    const bool isPunycode = (lowerHost.rfind("xn--", 0) == 0) ||
                            (lowerHost.find(".xn--") != std::string::npos);

    result.kind = PayloadKind::Link;
    result.link.url = std::string(trimmed);
    result.link.scheme = isHttps ? "https" : "http";
    result.link.host = lowerHost;
    result.link.isSecure = isHttps;
    result.link.hasUserInfo = hasUserInfo;
    result.link.isPunycode = isPunycode;
    result.title = lowerHost;
    result.subtitle = std::string(rest);
    return true;
}

bool parseOtpAuth(std::string_view trimmed, ParsedPayload &result)
{
    if (!startsWithIgnoreCase(trimmed, "otpauth://"))
        return false;

    const auto rest = trimmed.substr(10);
    const auto slash = rest.find('/');
    if (slash == std::string_view::npos)
        return false;

    const std::string type = toUpper(rest.substr(0, slash));
    if (type != "TOTP" && type != "HOTP")
        return false;

    const auto afterType = rest.substr(slash + 1);
    const auto qPos = afterType.find('?');
    const auto rawLabel = (qPos == std::string_view::npos) ? afterType : afterType.substr(0, qPos);
    const auto rawQuery = (qPos == std::string_view::npos) ? std::string_view{} : afterType.substr(qPos + 1);

    const std::string label = percentDecode(rawLabel);
    std::string labelIssuer;
    std::string account = label;
    const auto colon = label.find(':');
    if (colon != std::string::npos) {
        labelIssuer = std::string(trim(std::string_view(label).substr(0, colon)));
        account = std::string(trim(std::string_view(label).substr(colon + 1)));
    }

    OtpAuthData otp;
    otp.uri = std::string(trimmed);
    otp.type = type;
    otp.issuer = labelIssuer;
    otp.account = account;

    for (const auto &[key, val] : parseQuery(rawQuery)) {
        const std::string lowerKey = toLower(key);
        if (lowerKey == "secret") {
            otp.secret = val;
        } else if (lowerKey == "issuer" && !val.empty()) {
            otp.issuer = val;
        } else if (lowerKey == "algorithm" && !val.empty()) {
            otp.algorithm = toUpper(val);
        } else if (lowerKey == "digits") {
            int d = 0;
            if (parseInt(val, d) && d > 0)
                otp.digits = d;
        } else if (lowerKey == "period") {
            int p = 0;
            if (parseInt(val, p) && p > 0)
                otp.period = p;
        } else if (lowerKey == "counter") {
            long long c = 0;
            if (parseLongLong(val, c) && c >= 0)
                otp.counter = c;
        }
    }

    if (otp.secret.empty())
        return false;

    result.kind = PayloadKind::OtpAuth;
    result.otp = std::move(otp);
    result.title = !result.otp.issuer.empty() ? result.otp.issuer
                 : (!result.otp.account.empty() ? result.otp.account : result.otp.type);
    if (!result.otp.issuer.empty() && !result.otp.account.empty())
        result.subtitle = result.otp.issuer + " (" + result.otp.account + ")";
    else
        result.subtitle = result.title;
    return true;
}

bool parseWifi(std::string_view trimmed, ParsedPayload &result)
{
    if (!startsWithIgnoreCase(trimmed, "WIFI:"))
        return false;

    const auto body = trimmed.substr(5);
    WifiData wifi;

    std::size_t i = 0;
    while (i < body.size()) {
        if (body[i] == ';') {
            ++i;
            continue;
        }
        const auto colon = body.find(':', i);
        if (colon == std::string_view::npos)
            break;

        const std::string key = toUpper(body.substr(i, colon - i));
        i = colon + 1;

        std::string value;
        while (i < body.size()) {
            if (body[i] == '\\' && i + 1 < body.size()) {
                value.push_back(body[i + 1]);
                i += 2;
            } else if (body[i] == ';') {
                ++i;
                break;
            } else {
                value.push_back(body[i]);
                ++i;
            }
        }

        if (key == "S") {
            wifi.ssid = std::move(value);
        } else if (key == "T") {
            const std::string upper = toUpper(value);
            wifi.security = (upper.empty() || upper == "NOPASS") ? "Open" : upper;
        } else if (key == "P") {
            wifi.password = std::move(value);
        } else if (key == "H") {
            const std::string lower = toLower(value);
            wifi.hidden = (lower == "true" || lower == "1");
        }
    }

    if (wifi.ssid.empty())
        return false;

    if (wifi.security.empty())
        wifi.security = wifi.password.empty() ? "Open" : "WPA";

    result.kind = PayloadKind::Wifi;
    result.wifi = std::move(wifi);
    result.title = result.wifi.ssid;
    result.subtitle = result.wifi.ssid + " (" + result.wifi.security + ")";
    return true;
}

bool parseEmail(std::string_view trimmed, ParsedPayload &result)
{
    if (!startsWithIgnoreCase(trimmed, "mailto:"))
        return false;

    const auto rest = trimmed.substr(7);
    const auto qPos = rest.find('?');
    const auto rawAddr = (qPos == std::string_view::npos) ? rest : rest.substr(0, qPos);
    const auto rawQuery = (qPos == std::string_view::npos) ? std::string_view{} : rest.substr(qPos + 1);

    EmailData email;
    email.address = percentDecode(rawAddr);
    if (email.address.empty())
        return false;

    for (const auto &[key, val] : parseQuery(rawQuery)) {
        const std::string lowerKey = toLower(key);
        if (lowerKey == "subject")
            email.subject = val;
        else if (lowerKey == "body")
            email.body = val;
    }

    result.kind = PayloadKind::Email;
    result.email = std::move(email);
    result.title = result.email.address;
    result.subtitle = !result.email.subject.empty() ? result.email.subject : result.email.address;
    return true;
}

bool parseVCard(std::string_view trimmed, ParsedPayload &result)
{
    if (!startsWithIgnoreCase(trimmed, "BEGIN:VCARD"))
        return false;

    VCardData card;
    std::istringstream stream{std::string(trimmed)};
    std::string line;
    while (std::getline(stream, line)) {
        if (!line.empty() && line.back() == '\r')
            line.pop_back();
        const auto colon = line.find(':');
        if (colon == std::string::npos)
            continue;

        const std::string_view rawKey(line.data(), colon);
        const auto semi = rawKey.find(';');
        const std::string key = toUpper(semi == std::string_view::npos ? rawKey : rawKey.substr(0, semi));
        const std::string value = std::string(trim(std::string_view(line).substr(colon + 1)));

        if (value.empty())
            continue;
        if (key == "FN" && card.fullName.empty())
            card.fullName = value;
        else if (key == "ORG" && card.organization.empty())
            card.organization = value;
        else if (key == "TEL" && card.phone.empty())
            card.phone = value;
        else if (key == "EMAIL" && card.email.empty())
            card.email = value;
        else if (key == "URL" && card.url.empty())
            card.url = value;
    }

    if (card.fullName.empty() && card.email.empty() && card.phone.empty())
        return false;

    result.kind = PayloadKind::VCard;
    result.vcard = std::move(card);
    result.title = !result.vcard.fullName.empty() ? result.vcard.fullName : "Contact";
    result.subtitle = !result.vcard.organization.empty() ? result.vcard.organization
                    : (!result.vcard.email.empty() ? result.vcard.email : result.vcard.phone);
    return true;
}

} // namespace

std::string percentDecode(std::string_view input)
{
    std::string out;
    out.reserve(input.size());
    for (std::size_t i = 0; i < input.size(); ++i) {
        if (input[i] == '%' && i + 2 < input.size()) {
            const int hi = hexValue(input[i + 1]);
            const int lo = hexValue(input[i + 2]);
            if (hi >= 0 && lo >= 0) {
                out.push_back(static_cast<char>((hi << 4) | lo));
                i += 2;
                continue;
            }
        }
        out.push_back(input[i]);
    }
    return out;
}

ParsedPayload parsePayload(std::string_view raw)
{
    ParsedPayload result;
    result.raw = std::string(raw);

    const auto trimmed = trim(raw);
    if (trimmed.empty()) {
        result.kind = PayloadKind::Text;
        result.title = "Empty";
        return result;
    }

    if (parseLink(trimmed, result))    return result;
    if (parseOtpAuth(trimmed, result)) return result;
    if (parseWifi(trimmed, result))    return result;
    if (parseEmail(trimmed, result))   return result;
    if (parseVCard(trimmed, result))   return result;

    result.kind = PayloadKind::Text;
    result.title = firstLinePreview(trimmed, 40);
    result.subtitle = firstLinePreview(trimmed, 72);
    return result;
}

} // namespace qrious
