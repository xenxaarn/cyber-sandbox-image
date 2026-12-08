# cyber-sandbox-image

Ubuntu 24.04 (`x86_64`) Firecracker `ext4` rootfs image purpose-built for AI-driven reverse engineering, binary exploitation, malware triage, symbolic execution, fuzzing, and CTF/security research.

## Included Stack

- **System & Compilers:** Ubuntu 24.04 (`x86_64`), `systemd`, root-only (`24G` sparse `ext4` image), Python 3.12, `gcc`/`g++` (with multilib), `clang`, `llvm`, `nasm`, `yasm`, `cmake`, OpenJDK 21 JRE (headless), Ruby, Perl, `ripgrep`, `fd-find`, `tmux`, `neovim`
- **Decompilers & Static Analysis:** Ghidra (`analyzeHeadless` + `pyghidra`), `radare2` (`r2pipe`), `rizin` (`rzpipe`), `jadx` (CLI), `apktool`, `pycdc`/`pycdas`, `wabt` (`wasm2wat`, `wasm-decompile`), `flare-capa`, `flare-floss`, `yara`
- **Debuggers & Dynamic Instrumentation:** `gdb`, `gdb-multiarch`, `pwndbg`, `GEF`, `PEDA` (with `gdb-pwndbg`, `gdb-gef`, `gdb-peda`, and `gdb-switch`), `lldb`, `valgrind`, `frida-tools`, `strace`, `ltrace`
- **Multi-Arch Emulation:** `qemu-user`, `qemu-user-static`, `binutils-multiarch`
- **Symbolic Execution, Solving & Pwn:** `angr`, `z3-solver`, `pwntools`, `capstone`, `keystone-engine`, `unicorn`, `qiling`, `ropper`, `ROPgadget`, `one_gadget`, `seccomp-tools`, `binary-refinery`, `lief`, `pefile`, `pyelftools`, `pycryptodome`
- **Fuzzing, Forensics & Networking:** `afl++`, `binwalk`, `upx-ucl`, `squashfs-tools`, `sleuthkit`, `exiftool`, `ssdeep`, `zsteg`, `john`, `nmap`, `tcpdump`, `tshark`, `socat`, `netcat-openbsd`, `scapy`
- **Directories:** `/workspace`, `/mnt/user-data/{uploads,outputs,tool_results}`, `/mnt/skills/{public,examples,plugins}`, `/mnt/transcripts`, `/mnt/attach`, `/mnt/sandboxing/model_tools_env`

## Download Prebuilt Image

```bash
./download-rootfs.sh
```

## Build from Source (Linux)

```bash
sudo ./build-rootfs.sh
```

## Notes

- **Kernel not included.** Supply your own Firecracker-compatible `vmlinux` and boot config (`console=ttyS0 reboot=k panic=1 pci=off`).
- **Insecure by design.** `root` has an empty password, SSH allows root and empty-password login, and the serial console auto-logs in as `root`. Never expose the VM to an untrusted network.
- Set `GH_TOKEN` to avoid GitHub API rate limits in `download-rootfs.sh`.
