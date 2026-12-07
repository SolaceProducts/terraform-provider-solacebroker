# Agent Instructions

## Dependencies and the FIPS-Capable Build

The FIPS-capable provider must do all its cryptography through Go's standard library, which uses the validated Go Cryptographic Module. When a change adds a Go module to the provider binary (not test-only), or updates one, check whether it implements cryptography itself: ciphers, hashes, signatures, key exchange, TLS or SSH, random-number generation, or key derivation. Examples of such modules include `golang.org/x/crypto`, `github.com/cloudflare/circl`, `github.com/google/s2a-go`, and `github.com/go-jose/go-jose`. A module can implement cryptography even if its path doesn't contain "crypto". If a module implements cryptography, raise it on the PR; don't accept it silently because CI passes. Adding a module to `scripts/fips-modules.txt` is the decision point: say in the PR why the new module doesn't implement cryptography.
