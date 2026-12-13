FROM --platform=linux/amd64 archlinux:latest
# Test-only container: Omarchy's package repo with signature checks off (throwaway build box, never a real system).
RUN sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf \
 && printf '\n[omarchy]\nSigLevel = Never\nServer = https://pkgs.omarchy.org/stable/$arch\n' >> /etc/pacman.conf \
 && pacman -Syu --noconfirm --needed base-devel dkms git linux-omarchy-headers curl xz zstd kmod sudo \
 && useradd -m builder && echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/builder
