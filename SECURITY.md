# Security policy

This project modifies a kernel-mode display driver and is inherently high risk.

- Never distribute certificate private keys.
- Never install an untrusted test root.
- Never patch an unknown driver build by bypassing hash/layout checks.
- Test only with an offline recovery path.
- Do not include proprietary driver binaries in issues or pull requests.

For a vulnerability in this repository's own code, open a GitHub security advisory instead of publishing exploitation details in a normal issue.
