# Contributing

Issues and pull requests are welcome, especially results from other Renoir/Lucienne systems.

## Result report template

Please include:

- laptop/desktop model;
- APU model;
- complete GPU Hardware ID from Device Manager;
- internal/external display and native resolution;
- Windows 7 edition and architecture;
- source driver version, size and SHA-256;
- patch build parameters;
- patched driver SHA-256;
- visible sequence from boot through driver takeover;
- basic-theme result;
- Aero result;
- whether the machine remained responsive and how it was recovered.

Do not upload proprietary AMD/Microsoft binaries, VHDs, certificate private keys, serial numbers or unrelated personal logs.

## New binary profiles

A profile for another `amdkmdag.sys` build must include independently reviewed:

- exact source SHA-256 and PE layout;
- callback registration instruction bytes;
- original callback addresses;
- structure-layout evidence;
- a reversible test result on an isolated system.

Do not submit a change that merely disables the source hash check.
