#!/bin/bash
# recon.sh - Comprehensive Automated Domain/IP Reconnaissance Tool
# Author: 0xJSB
# Tools used: dig, host, nslookup, whois, curl
# Features: WHOIS, full DNS records, reverse lookup, zone transfer test,
#           host/nslookup output, crt.sh subdomains, DNSdumpster, Wayback URLs

set -euo pipefail

# Colors
RED='\033[1;31m'
GREEN='\033[1;32m'
BLUE='\033[1;34m'
NC='\033[0m'

print_section() {
    echo -e "\n${BLUE}[+] $1${NC}"
    echo "----------------------------------------"
}

run_cmd() {
    echo -e "${GREEN}[*] $1${NC}"
    eval "$2" 2>/dev/null || echo -e "${RED}[-] Command failed or no output${NC}"
    echo
}

# Input
if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <domain or IP>"
    exit 1
fi

TARGET="$1"

# Detect if IP or domain
if [[ $TARGET =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
    TYPE="IP"
else
    TYPE="domain"
fi

# 1. WHOIS
print_section "WHOIS Information"
run_cmd "Running whois $TARGET" "whois $TARGET"

# 2. Basic host & nslookup
print_section "Host & nslookup Output"
run_cmd "host $TARGET" "host $TARGET"
run_cmd "nslookup $TARGET" "nslookup $TARGET"

# 3. Comprehensive DNS Records (dig)
print_section "DNS Records (dig)"

run_cmd "Default A record" "dig $TARGET"
run_cmd "A records" "dig $TARGET A +short"
run_cmd "AAAA records" "dig $TARGET AAAA +short"
run_cmd "MX records" "dig $TARGET MX +short"
run_cmd "NS records" "dig $TARGET NS +short"
run_cmd "TXT records" "dig $TARGET TXT +short"
run_cmd "CNAME records" "dig $TARGET CNAME +short"
run_cmd "SOA record" "dig $TARGET SOA +short"
run_cmd "ANY record (may be incomplete)" "dig $TARGET ANY +short"
run_cmd "DNS resolution via 1.1.1.1" "dig @1.1.1.1 $TARGET +short"
run_cmd "Full DNS trace" "dig $TARGET +trace"

if [[ $TYPE == "IP" ]]; then
    run_cmd "Reverse PTR lookup" "dig -x $TARGET +short"
else
    run_cmd "Short answer" "dig $TARGET +short"
fi

# 4. Reverse lookups for all A records
if [[ $TYPE == "domain" ]]; then
    print_section "Reverse DNS Lookups for A Records"
    for ip in $(dig +short A "$TARGET"); do
        [[ -n "$ip" ]] && run_cmd "Reverse lookup $ip" "host $ip || dig -x $ip +short"
    done
fi

# 5. Zone Transfer Attempt
print_section "Zone Transfer Attempt (AXFR)"
for ns in $(dig +short NS "$TARGET" | grep -v '\.$' | sed 's/\.$//'); do
    [[ -n "$ns" ]] && run_cmd "Trying AXFR @ $ns" "dig AXFR $TARGET @$ns"
done

# 6. Subdomain Enumeration via crt.sh
if [[ $TYPE == "domain" ]]; then
    print_section "Subdomains from crt.sh (Certificate Transparency)"
    run_cmd "Fetching from crt.sh" "curl -s \"https://crt.sh/?q=%25.$TARGET&output=json\" | jq -r '.[].name_value' | sed 's/^\*\.//' | sort -u"
fi

# 7. DNSdumpster lookup
if [[ $TYPE == "domain" ]]; then
    print_section "DNSdumpster Results"
    echo -e "${GREEN}[*] Opening DNSdumpster (requires manual captcha if blocked)${NC}"
    echo "https://dnsdumpster.com/"
    echo "Search for: $TARGET"
    echo "Or direct image map (may expire): https://api.hackertarget.com/hostsearch/?q=$TARGET"
    run_cmd "Host search via hackertarget API (alternative)" "curl -s \"https://api.hackertarget.com/hostsearch/?q=$TARGET\" | column -t -s ','"
fi

# 8. Wayback Machine archived URLs
if [[ $TYPE == "domain" ]]; then
    print_section "Wayback Machine URLs (last 100)"
    run_cmd "Fetching from archive.org" "curl -s \"https://web.archive.org/cdx/search/cdx?url=*.$TARGET&output=json&limit=100\" | jq -r '.[1:][] | .[2]' | sort -u"
fi

echo -e "${BLUE}[+] Reconnaissance complete for $TARGET${NC}"
