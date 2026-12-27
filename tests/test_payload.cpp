#include "parser/payload.h"

#include <cstdlib>
#include <iostream>
#include <string>

namespace {

int g_failures = 0;

void check(bool condition, const char *expr, int line)
{
    if (!condition) {
        std::cerr << "FAIL (line " << line << "): " << expr << '\n';
        ++g_failures;
    }
}

#define CHECK(expr) check((expr), #expr, __LINE__)

void testLinks()
{
    const auto p = qrious::parsePayload("https://github.com/freesbee-desktop/freesbee/releases");
    CHECK(p.kind == qrious::PayloadKind::Link);
    CHECK(p.link.scheme == "https");
    CHECK(p.link.host == "github.com");
    CHECK(p.link.isSecure);
    CHECK(!p.link.hasUserInfo);
    CHECK(!p.link.isPunycode);
    CHECK(p.title == "github.com");

    const auto http = qrious::parsePayload("  HTTP://Example.ORG:8080/path?a=1  ");
    CHECK(http.kind == qrious::PayloadKind::Link);
    CHECK(http.link.scheme == "http");
    CHECK(http.link.host == "example.org");
    CHECK(!http.link.isSecure);

    const auto tricky = qrious::parsePayload("https://trusted.com@xn--80ak6aa92e.com/login");
    CHECK(tricky.kind == qrious::PayloadKind::Link);
    CHECK(tricky.link.hasUserInfo);
    CHECK(tricky.link.isPunycode);
    CHECK(tricky.link.host == "xn--80ak6aa92e.com");

    // A browser opens evil.com here: the host shown must be the same.
    const auto backslash = qrious::parsePayload("https://evil.com\\@bank.com/login");
    CHECK(backslash.kind == qrious::PayloadKind::Link);
    CHECK(backslash.link.host == "evil.com");
    CHECK(!backslash.link.hasUserInfo);
}

void testOtpAuth()
{
    const auto p = qrious::parsePayload(
        "otpauth://totp/GitHub:jr%40freesbee.dev?secret=JBSWY3DPEHPK3PXP&issuer=GitHub&algorithm=SHA256&digits=8&period=60");
    CHECK(p.kind == qrious::PayloadKind::OtpAuth);
    CHECK(p.otp.type == "TOTP");
    CHECK(p.otp.issuer == "GitHub");
    CHECK(p.otp.account == "jr@freesbee.dev");
    CHECK(p.otp.secret == "JBSWY3DPEHPK3PXP");
    CHECK(p.otp.algorithm == "SHA256");
    CHECK(p.otp.digits == 8);
    CHECK(p.otp.period == 60);
    CHECK(p.title == "GitHub");

    // Defaults when optional params are omitted
    const auto minimal = qrious::parsePayload("otpauth://hotp/alice%40example.com?secret=ABCDEF&counter=42");
    CHECK(minimal.kind == qrious::PayloadKind::OtpAuth);
    CHECK(minimal.otp.type == "HOTP");
    CHECK(minimal.otp.account == "alice@example.com");
    CHECK(minimal.otp.algorithm == "SHA1");
    CHECK(minimal.otp.digits == 6);
    CHECK(minimal.otp.counter == 42);

    // Missing secret should fall back to plain text
    const auto broken = qrious::parsePayload("otpauth://totp/GitHub:jr");
    CHECK(broken.kind == qrious::PayloadKind::Text);
}

void testWifi()
{
    const auto p = qrious::parsePayload(R"(WIFI:T:WPA;S:Studio\;5G;P:s3cr\:t\\pass;H:true;;)");
    CHECK(p.kind == qrious::PayloadKind::Wifi);
    CHECK(p.wifi.ssid == "Studio;5G");
    CHECK(p.wifi.security == "WPA");
    CHECK(p.wifi.password == R"(s3cr:t\pass)");
    CHECK(p.wifi.hidden);
    CHECK(p.title == "Studio;5G");

    const auto openNet = qrious::parsePayload("WIFI:T:nopass;S:CafeGuest;;");
    CHECK(openNet.kind == qrious::PayloadKind::Wifi);
    CHECK(openNet.wifi.ssid == "CafeGuest");
    CHECK(openNet.wifi.security == "Open");
    CHECK(openNet.wifi.password.empty());
}

void testEmail()
{
    const auto p = qrious::parsePayload("mailto:hello@freesbee.dev?subject=Hello%20QRious&body=Line%201");
    CHECK(p.kind == qrious::PayloadKind::Email);
    CHECK(p.email.address == "hello@freesbee.dev");
    CHECK(p.email.subject == "Hello QRious");
    CHECK(p.email.body == "Line 1");
}

void testVCard()
{
    const auto p = qrious::parsePayload(
        "BEGIN:VCARD\r\n"
        "VERSION:3.0\r\n"
        "FN:Ada Lovelace\r\n"
        "ORG:Analytical Engine\r\n"
        "TEL;TYPE=CELL:+5511999999999\r\n"
        "EMAIL:ada@example.org\r\n"
        "END:VCARD");
    CHECK(p.kind == qrious::PayloadKind::VCard);
    CHECK(p.vcard.fullName == "Ada Lovelace");
    CHECK(p.vcard.organization == "Analytical Engine");
    CHECK(p.vcard.phone == "+5511999999999");
    CHECK(p.vcard.email == "ada@example.org");
}

void testPlainText()
{
    const auto p = qrious::parsePayload("Hello from QRious!\nSecond line");
    CHECK(p.kind == qrious::PayloadKind::Text);
    CHECK(p.title == "Hello from QRious!");
    CHECK(p.raw == "Hello from QRious!\nSecond line");
}

} // namespace

int main()
{
    testLinks();
    testOtpAuth();
    testWifi();
    testEmail();
    testVCard();
    testPlainText();

    if (g_failures > 0) {
        std::cerr << g_failures << " test failure(s).\n";
        return EXIT_FAILURE;
    }
    std::cout << "All payload parser tests passed.\n";
    return EXIT_SUCCESS;
}
