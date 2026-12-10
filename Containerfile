FROM docker.io/library/ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive QT_QPA_PLATFORM=xcb
RUN dpkg --add-architecture i386 && apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl wget git sudo locales xterm build-essential m4 tcsh csh flex bison autoconf automake libtool \
    libtinfo6 libncurses6 libx11-6 libxext6 libxrender1 libxtst6 libxi6 libfreetype6 fontconfig libnss3 libasound2t64 libgtk-3-0 libgbm1 \
    libusb-1.0-0 libftdi1-2 udev usbutils libx11-dev tcl-dev tk-dev libcairo2-dev mesa-common-dev libglu1-mesa-dev \
    libncurses-dev libreadline-dev libxaw7-dev libxmu-dev libxpm-dev python3 python3-pip python3-pil \
    libc6:i386 libncurses6:i386 libstdc++6:i386 libx11-6:i386 libxext6:i386 libxft2:i386 libxrender1:i386 \
    libxtst6:i386 libxi6:i386 libfreetype6:i386 libfontconfig1:i386 libsm6:i386 libice6:i386 zlib1g:i386 libpng16-16t64:i386 \
    && locale-gen en_US.UTF-8 && rm -rf /var/lib/apt/lists/*
