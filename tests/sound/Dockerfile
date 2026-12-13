# Test image for the kit's speaker EQ: Arch with PipeWire, WirePlumber and sox.
# Build: docker build -t macbook-kit-sound-test tests/sound
FROM --platform=linux/amd64 archlinux:latest
RUN sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf \
 && pacman -Syu --noconfirm --needed pipewire wireplumber pipewire-pulse libpulse alsa-utils sox jq python gcc \
 && pacman -Q pipewire wireplumber
# Test-only: under qemu-user (an amd64 image on an Arm Mac) there are no priority-inheritance futexes,
# which PipeWire's data loops ask for. Harmless on a real amd64 machine.
RUN printf '#include <pthread.h>\nint pthread_mutexattr_setprotocol(pthread_mutexattr_t *a, int p){(void)a;(void)p;return 0;}\n' > /tmp/nopi.c \
 && gcc -shared -fPIC -O2 -o /usr/local/lib/libnopi.so /tmp/nopi.c && echo /usr/local/lib/libnopi.so > /etc/ld.so.preload
