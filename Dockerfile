FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive \
    PIP_BREAK_SYSTEM_PACKAGES=1 \
    GHIDRA_INSTALL_DIR=/opt/ghidra \
    PWNDBG_NO_AUTOUPDATE=1 \
    PATH="/opt/ghidra/support:/opt/jadx/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

# 1. Base system, init (for Firecracker boot), languages & build tools
RUN apt-get update && apt-get install -y --no-install-recommends \
    systemd systemd-sysv dbus udev iproute2 iputils-ping ca-certificates curl wget gnupg \
    openssh-server unzip p7zip-full xz-utils jq \
    python3 python3-pip python3-venv python3-dev pipx \
    build-essential gcc-multilib g++-multilib clang llvm nasm yasm cmake pkg-config \
    openjdk-21-jre-headless ruby ruby-dev perl git \
    vim neovim tmux ripgrep fd-find \
    && rm -rf /var/lib/apt/lists/*

# 2. Reverse engineering, binary triage, debugging, emulation, fuzzing & forensics
RUN apt-get update && apt-get install -y --no-install-recommends \
    file binutils binutils-multiarch patchelf elfutils \
    strace ltrace gdb gdb-multiarch lldb valgrind \
    qemu-user qemu-user-static \
    upx-ucl binwalk squashfs-tools yara sleuthkit \
    libimage-exiftool-perl xxd bsdextrautils ssdeep \
    afl++ wabt apktool john \
    nmap tcpdump tshark socat netcat-openbsd \
    && rm -rf /var/lib/apt/lists/*

# 3. Python reverse engineering, symbolic execution, SMT & malware analysis suite
RUN pip3 install --no-cache-dir --ignore-installed \
    pwntools \
    angr \
    z3-solver \
    capstone \
    keystone-engine \
    unicorn \
    qiling \
    ropper \
    ROPgadget \
    r2pipe \
    rzpipe \
    pefile \
    pyelftools \
    lief \
    pycryptodome \
    frida-tools \
    binary-refinery \
    flare-capa \
    flare-floss \
    yara-python \
    scapy \
    pyghidra \
    xdis

# 4. Ruby pwn, seccomp & stego helpers
RUN gem install --no-document one_gadget seccomp-tools zsteg

# 5. radare2 (latest from source)
# sys/install.sh defaults to the `symstall` target, which installs symlinks
# pointing back into the build tree (/tmp/radare2). Once the source is deleted
# those links are dangling and r2 is gone. --install copies real files instead;
# verify r2 both before and after removing the source tree.
RUN git clone --depth 1 https://github.com/radareorg/radare2 /tmp/radare2 && \
    /tmp/radare2/sys/install.sh --install --without-pull && \
    ldconfig && \
    r2 -v && \
    rm -rf /tmp/radare2 && \
    r2 -v

# 6. Rizin (latest release)
RUN RIZIN_URL=$(curl -fsSL https://api.github.com/repos/rizinorg/rizin/releases/latest \
    | jq -r '.assets[] | select(.name | test("linux-x86_64\\.tar\\.xz$")) | .browser_download_url' | head -n1) && \
    if [ -n "$RIZIN_URL" ]; then \
      curl -fsSL "$RIZIN_URL" -o /tmp/rizin.tar.xz && \
      tar -xf /tmp/rizin.tar.xz -C /usr/local --strip-components=1 && \
      rm -f /tmp/rizin.tar.xz; \
    fi

# 7. Ghidra (headless analyzer via analyzeHeadless + PyGhidra)
RUN GHIDRA_URL=$(curl -fsSL https://api.github.com/repos/NationalSecurityAgency/ghidra/releases/latest \
    | jq -r '.assets[] | select(.name | endswith(".zip")) | .browser_download_url' | head -n1) && \
    curl -fsSL "$GHIDRA_URL" -o /tmp/ghidra.zip && \
    unzip -q /tmp/ghidra.zip -d /opt && \
    mv /opt/ghidra_* /opt/ghidra && \
    rm -f /tmp/ghidra.zip

# 8. JADX (Android/Java CLI decompiler)
RUN JADX_URL=$(curl -fsSL https://api.github.com/repos/skylot/jadx/releases/latest \
    | jq -r '.assets[] | select(.name | test("jadx-.*\\.zip$")) | .browser_download_url' | head -n1) && \
    if [ -n "$JADX_URL" ]; then \
      curl -fsSL "$JADX_URL" -o /tmp/jadx.zip && \
      mkdir -p /opt/jadx && \
      unzip -q /tmp/jadx.zip -d /opt/jadx && \
      rm -f /tmp/jadx.zip; \
    fi

# 9. pycdc (Python bytecode decompiler)
RUN git clone --depth 1 https://github.com/zrax/pycdc /tmp/pycdc && \
    cmake -S /tmp/pycdc -B /tmp/pycdc/build && \
    cmake --build /tmp/pycdc/build -j"$(nproc)" && \
    cp /tmp/pycdc/build/pycdc /tmp/pycdc/build/pycdas /usr/local/bin/ && \
    rm -rf /tmp/pycdc

# 10. GDB plugins: pwndbg, GEF & PEDA with instant launchers + switcher
# Pwndbg checks the hash of uv.lock on startup and tries `uv sync` when it does
# not match. This image is offline, so persist the hash and also set
# PWNDBG_NO_AUTOUPDATE=1 in the launcher and /etc/environment.
RUN git clone --depth 1 https://github.com/pwndbg/pwndbg /opt/pwndbg && \
    cd /opt/pwndbg && ./setup.sh && \
    sha256sum uv.lock | awk '{print $1}' > .venv/uv.lock.hash && \
    curl -fsSL https://gef.blah.cat/py -o /opt/gef.py && \
    git clone --depth 1 https://github.com/longld/peda.git /opt/peda && \
    printf '#!/bin/sh\nPWNDBG_NO_AUTOUPDATE=1 exec gdb -q -x /opt/pwndbg/gdbinit.py "$@"\n' > /usr/local/bin/gdb-pwndbg && \
    printf '#!/bin/sh\nexec gdb -q -x /opt/gef.py "$@"\n' > /usr/local/bin/gdb-gef && \
    printf '#!/bin/sh\nexec gdb -q -x /opt/peda/peda.py "$@"\n' > /usr/local/bin/gdb-peda && \
    printf '#!/bin/sh\ncase "$1" in\n  pwndbg) echo "source /opt/pwndbg/gdbinit.py" > /root/.gdbinit ;;\n  gef) echo "source /opt/gef.py" > /root/.gdbinit ;;\n  peda) echo "source /opt/peda/peda.py" > /root/.gdbinit ;;\n  none) rm -f /root/.gdbinit ;;\n  *) echo "Usage: gdb-switch {pwndbg|gef|peda|none}" >&2; exit 1 ;;\nesac\n' > /usr/local/bin/gdb-switch && \
    chmod +x /usr/local/bin/gdb-pwndbg /usr/local/bin/gdb-gef /usr/local/bin/gdb-peda /usr/local/bin/gdb-switch

# 11. Mount points, workspace & model_tools_env directory
RUN mkdir -p \
    /mnt/user-data/uploads /mnt/user-data/outputs /mnt/user-data/tool_results \
    /mnt/skills/public /mnt/skills/examples /mnt/skills/plugins \
    /mnt/transcripts /mnt/attach /mnt/sandboxing/model_tools_env \
    /workspace

# 12. Runtime env (Dockerfile ENV is lost on `docker export`, so persist it in the rootfs)
RUN printf '%s\n' \
    'PATH="/opt/ghidra/support:/opt/jadx/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"' \
    'GHIDRA_INSTALL_DIR=/opt/ghidra' \
    'PIP_BREAK_SYSTEM_PACKAGES=1' \
    'PWNDBG_NO_AUTOUPDATE=1' > /etc/environment

# 13. Root-only setup (no sudo) + clean machine-id for Firecracker
RUN passwd -d root \
    && sed -i 's/#PermitRootLogin.*/PermitRootLogin yes/' /etc/ssh/sshd_config \
    && sed -i 's/#PermitEmptyPasswords.*/PermitEmptyPasswords yes/' /etc/ssh/sshd_config \
    && truncate -s 0 /etc/machine-id

WORKDIR /workspace
