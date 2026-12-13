FROM --platform=linux/amd64 archlinux:latest
# Test-only container: Omarchy's package repo with signature checks off (throwaway build box, never a real system).
# The kernel package is installed so its modules tree and image are owned by pacman, as on a real install;
# its boot-image hook is switched off (a container has nothing to boot).
RUN sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf \
 && sed -i 's/^#\?NoExtract.*/NoExtract = usr\/share\/libalpm\/hooks\/90-mkinitcpio-install.hook usr\/share\/libalpm\/hooks\/60-mkinitcpio-remove.hook/' /etc/pacman.conf \
 && printf '\n[omarchy]\nSigLevel = Never\nServer = https://pkgs.omarchy.org/stable/$arch\n' >> /etc/pacman.conf \
 && pacman -Syu --noconfirm --needed base-devel dkms git linux-omarchy linux-omarchy-headers curl xz zstd kmod sudo shellcheck python iw \
 && useradd -m builder && echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/builder
