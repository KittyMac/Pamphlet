define DOCKER_BUILD_TOOL
	swift package resolve
	docker buildx build --file Dockerfile-$(1) --platform linux/amd64,linux/arm64 --push -t kittymac/pamphlet-$(1) .
	
	docker pull kittymac/pamphlet-$(1):latest
	mkdir -p ./dist/PamphletTool-$(1).artifactbundle/PamphletTool-arm64/bin/
	mkdir -p ./dist/PamphletTool-$(1).artifactbundle/PamphletTool-amd64/bin/
	mkdir -p ./dist/PamphletTool-$(1).artifactbundle/PamphletTool-macos/bin/
	
	swift package resolve
	docker run --platform linux/arm64 --rm -v $(DIST):/outTemp kittymac/pamphlet-$(1) /bin/bash -lc 'cp PamphletTool /outTemp/PamphletTool-$(1).artifactbundle/PamphletTool-arm64/bin/PamphletTool'
	docker run --platform linux/amd64 --rm -v $(DIST):/outTemp kittymac/pamphlet-$(1) /bin/bash -lc 'cp PamphletTool /outTemp/PamphletTool-$(1).artifactbundle/PamphletTool-amd64/bin/PamphletTool'
	cp ./dist/PamphletTool ./dist/PamphletTool-$(1).artifactbundle/PamphletTool-macos/bin/PamphletTool
	
	rm -f ./dist/PamphletTool-$(1).zip
	cd ./dist && zip -r ./PamphletTool-$(1).zip ./PamphletTool-$(1).artifactbundle
	
	sleep 10
endef

DIST:=$(shell cd dist && pwd)
SWIFT_BUILD_FLAGS=--configuration release
PROJECTNAME := $(shell basename `pwd`)
RELEASEVERSION := $(shell git describe)
RELEASENAME := PamphletTool-${RELEASEVERSION}.zip

.PHONY: all build clean xcode

all: build

.PHONY: build
build:
	swift build --triple arm64-apple-macosx $(SWIFT_BUILD_FLAGS) 
	swift build --triple x86_64-apple-macosx $(SWIFT_BUILD_FLAGS)
	-rm .build/PamphletTool
	lipo -create -output .build/PamphletTool .build/arm64-apple-macosx/release/PamphletTool .build/x86_64-apple-macosx/release/PamphletTool
	cp .build/PamphletTool ./dist/PamphletTool
	cp .build/PamphletTool ./dist/Pamphlet
	
build-windows:
	# note: you probably don't have make on windows, so you need to run these manually
	Stop-Process -Name "PamphletPackageTests.xctest"
	rm -Recurse -Force .build
	swift test
	swift build --configuration release
	cp .build/release/PamphletTool.exe ./dist/PamphletTool-windows-592.artifactbundle/PamphletTool-amd64/bin/PamphletTool.exe
	rm ./dist/PamphletTool-windows-592.zip
	Compress-Archive -Path ./dist/PamphletTool-windows-592.artifactbundle -DestinationPath ./dist/PamphletTool-windows-592.zip

.PHONY: clean
clean:
	rm -rf .build
	
.PHONY: clean-repo
clean-repo:
	rm -rf /tmp/clean-repo/
	mkdir -p /tmp/clean-repo/
	cd /tmp/clean-repo/ && git clone https://github.com/KittyMac/Pamphlet.git/
	cd /tmp/clean-repo/Pamphlet && cp -r dist ../dist.tmp && cp .git/config ../config
	cd /tmp/clean-repo/Pamphlet && git filter-repo --invert-paths --path dist
	cd /tmp/clean-repo/Pamphlet && mv ../dist.tmp dist && mv ../config .git/config
	cd /tmp/clean-repo/Pamphlet && git add dist
	cd /tmp/clean-repo/Pamphlet && git commit -a -m "clean-repo"
	open /tmp/clean-repo/Pamphlet
	# clean complete; manual push required
	# git push origin --force --all
	# git push origin --force --tags
	
.PHONY: update
update:
	swift package update

.PHONY: run
run:
	swift run $(SWIFT_BUILD_FLAGS)
	
.PHONY: test
test:
	swift test --configuration debug

.PHONY: install
install: clean build
	-rm ./dist/Pamphlet
	cp .build/PamphletTool ./dist/Pamphlet
	
	-rm /opt/homebrew/bin/pamphlet
	-cp .build/PamphletTool /opt/homebrew/bin/pamphlet
	
	-rm /usr/local/bin/pamphlet
	-cp .build/PamphletTool /usr/local/bin/pamphlet
	
	mkdir -p ./dist/PamphletTool-macOS-592.artifactbundle/PamphletTool-macos/bin/
	
	cp ./dist/PamphletTool ./dist/PamphletTool-macOS-592.artifactbundle/PamphletTool-macos/bin/PamphletTool
	
	rm -f ./dist/PamphletTool-macOS-592.zip
	cd ./dist && zip -r ./PamphletTool-macOS-592.zip ./PamphletTool-macOS-592.artifactbundle
	

.PHONY: tools
tools:
	make -C Tools
	./dist/Pamphlet --prefix=Tools --release ./Tools/Pamphlet ./Sources/PamphletFramework/Tools

.PHONY: tools-simple
tools-simple: install
	make -C Tools
	./dist/Pamphlet --prefix=Tools --release --disable-html --disable-js --disable-json ./Tools/Pamphlet ./Sources/PamphletFramework/Tools

.PHONY: release
release: install
# release: install docker focal-571 fedora38-573 focal-580 focal-592 jammy-580 jammy-592 noble-592

# focal-571:
# 	@$(call DOCKER_BUILD_TOOL,focal-571)
#
# focal-580:
# 	@$(call DOCKER_BUILD_TOOL,focal-580)
#
# focal-592:
# 	@$(call DOCKER_BUILD_TOOL,focal-592)
#
# jammy-580:
# 	@$(call DOCKER_BUILD_TOOL,jammy-580)
#
# jammy-592:
# 	@$(call DOCKER_BUILD_TOOL,jammy-592)
#
# noble-592:
# 	@$(call DOCKER_BUILD_TOOL,noble-592)
#
# fedora38-573:
# 	@$(call DOCKER_BUILD_TOOL,fedora38-573)

docker:
	-DOCKER_HOST=ssh://rjbowli@192.168.111.203 docker buildx create --name cluster_builder203 --platform linux/amd64
	-docker buildx create --name cluster_builder203 --platform linux/arm64 --append
	-docker buildx use cluster_builder203
	-docker buildx inspect --bootstrap
	-docker login

docker-shell:
	docker pull kittymac/pamphlet
	docker run --platform linux/arm64 --rm -it --entrypoint bash kittymac/pamphlet
