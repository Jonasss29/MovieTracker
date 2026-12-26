#!/usr/bin/env bash
# Shows which library pulls in the system OpenSSL and what our library exports.
app="$HOME/portable/app-linux"
echo "exported symbols: $(nm -D --defined-only "$app/lib/libsqlcipher4.so" | wc -l), openssl-like: $(nm -D --defined-only "$app/lib/libsqlcipher4.so" | grep -cE ' (EVP_|SSL_|CRYPTO_|RAND_|HMAC)')"
echo "in link-time dependencies:"
ldd "$app/movietracker_spike" | awk '{print $3}' | grep '^/' | while read -r l; do
  readelf -d "$l" 2>/dev/null | grep -qE 'NEEDED.*lib(crypto|ssl)' && echo "  $l"
done
strings "$app/lib/libsqlcipher4.so" | grep -E '^/.*(ssl|ossl)' | sort -u | head -5
strings "$app/lib/libsqlcipher4.so" | grep -E 'OPENSSLDIR|MODULESDIR|ENGINESDIR' | sort -u
ls -d ~/portable/data; ls -la ~/portable/data
