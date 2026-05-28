FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive

# Cài các tool cơ bản + thêm PPA deadsnakes (để lấy Python 3.9)
RUN apt-get update && apt-get install -y \
    software-properties-common gnupg2 curl \
    && add-apt-repository ppa:deadsnakes/ppa -y

# Cài build tools + Python 3.9
RUN apt-get update && apt-get install -y \
    build-essential ccache ecj fastjar file g++ gawk gettext \
    git libelf-dev libncurses5-dev libncursesw5-dev \
    libssl-dev python3.9 python3.9-dev python3.9-distutils \
    python3-distutils \
    subversion unzip zlib1g-dev wget rsync sudo \
    && apt-get clean

# Tải OpenWRT SDK cho Raspberry Pi 4B (bcm2711 = bcm27xx target)
WORKDIR /opt
RUN wget https://archive.openwrt.org/releases/23.05.2/targets/bcm27xx/bcm2711/openwrt-sdk-23.05.2-bcm27xx-bcm2711_gcc-12.3.0_musl.Linux-x86_64.tar.xz \
    && tar -xf openwrt-sdk-*.tar.xz \
    && mv openwrt-sdk-*/ openwrt-sdk \
    && rm -f openwrt-sdk-*.tar.xz

# Copy project vào và compile thử để kiểm tra môi trường
WORKDIR /workspace/openwrt-python-check
COPY . .
RUN make -C src/

CMD ["/bin/bash"]