IMAGE_NAME   = openwrt-dev:v1
CONTAINER_WS = /workspace/openwrt-python-check
SDK_PATH     = /opt/openwrt-sdk
PKG_NAME     = check_python
ARCH         = aarch64_cortex-a72

# Build Docker image
build-image:
	docker build -t $(IMAGE_NAME) .

# Compile binary trong container
all:
	docker run --rm \
		-v $(PWD):$(CONTAINER_WS) \
		-w $(CONTAINER_WS)/src \
		$(IMAGE_NAME) \
		make

# Chạy app để test
run:
	docker run --rm \
		-v $(PWD):$(CONTAINER_WS) \
		-w $(CONTAINER_WS)/src \
		$(IMAGE_NAME) \
		./check_python

# Cross-compile + đóng gói .ipk
package:
	docker run --rm \
		-v $(PWD):$(CONTAINER_WS) \
		$(IMAGE_NAME) /bin/bash -c "\
		mkdir -p $(SDK_PATH)/package/$(PKG_NAME) && \
		cp -r $(CONTAINER_WS)/src $(SDK_PATH)/package/$(PKG_NAME)/src && \
		cp $(CONTAINER_WS)/openwrt/Makefile $(SDK_PATH)/package/$(PKG_NAME)/Makefile && \
		cd $(SDK_PATH) && \
		make defconfig && \
		make package/$(PKG_NAME)/compile V=s && \
		cp bin/packages/$(ARCH)/base/$(PKG_NAME)*.ipk $(CONTAINER_WS)/"

# Xóa file sinh ra
clean:
	docker run --rm \
		-v $(PWD):$(CONTAINER_WS) \
		-w $(CONTAINER_WS)/src \
		$(IMAGE_NAME) \
		make clean
	rm -f *.ipk