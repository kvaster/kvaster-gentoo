# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

REIMS_COMMIT=665f778611595ebec442f5d232c564d36423c296
METAL2VULKAN_COMMIT=24496bd179568551f80654c08d47d3f69f917511
RUST_MIN_VER="1.98.1"

CRATES="
	ash@0.38.0+1.3.281
	bitflags@2.13.2
	block-buffer@0.10.4
	block-buffer@0.12.1
	block2@0.6.2
	cc@1.5.1
	cfg-if@1.0.5
	cmake@0.1.58
	cpufeatures@0.2.17
	cpufeatures@0.3.1
	crypto-common@0.1.7
	crypto-common@0.2.2
	digest@0.10.7
	digest@0.11.3
	dispatch2@0.3.1
	find-msvc-tools@0.1.14
	generic-array@0.14.7
	hybrid-array@0.4.15
	itoa@1.0.18
	libc@0.2.189
	libloading@0.8.9
	lock_api@0.4.14
	log@0.4.34
	mach2@0.7.0
	memchr@2.8.3
	objc2-app-kit@0.3.2
	objc2-core-foundation@0.3.2
	objc2-core-graphics@0.3.2
	objc2-encode@4.1.0
	objc2-exception-helper@0.1.1
	objc2-foundation@0.3.2
	objc2-io-surface@0.3.2
	objc2-metal@0.3.2
	objc2-quartz-core@0.3.2
	objc2@0.6.4
	parking_lot@0.12.5
	parking_lot_core@0.9.12
	proc-macro2@1.0.107
	quote@1.0.47
	redox_syscall@0.5.18
	rpkg-config@0.1.2
	scopeguard@1.2.0
	sdl3-src@3.4.18
	sdl3-sys@0.7.2+SDL-3.4.18
	serde@1.0.229
	serde_core@1.0.229
	serde_derive@1.0.229
	serde_json@1.0.151
	sha2@0.10.9
	sha2@0.11.1
	shlex@2.0.1
	smallvec@1.16.2
	syn@2.0.119
	syn@3.0.6
	thiserror-impl@2.0.21
	thiserror@2.0.21
	tikv-jemalloc-sys@0.7.1+5.3.1-0-g81034ce1f1373e37dc865038e1bc8eeecf559ce8
	tikv-jemallocator@0.7.0
	typenum@1.20.1
	unicode-ident@1.0.26
	version_check@0.9.5
	windows-link@0.2.1
	windows-sys@0.61.2
	zerocopy-derive@0.8.58
	zerocopy@0.8.58
	zmij@1.0.23
"

inherit cargo multilib

DESCRIPTION="Host library for the Reims macOS virtual GPU"
HOMEPAGE="https://github.com/steelbrain/reims-vgpu"
SRC_URI="
	https://codeload.github.com/steelbrain/reims-vgpu/tar.gz/${REIMS_COMMIT} -> reims-vgpu-${REIMS_COMMIT}.tar.gz
	https://codeload.github.com/steelbrain/metal2vulkan/tar.gz/${METAL2VULKAN_COMMIT} -> metal2vulkan-${METAL2VULKAN_COMMIT}.tar.gz
	${CARGO_CRATE_URIS}
"
S="${WORKDIR}/reims-vgpu-${REIMS_COMMIT}"

LICENSE="|| ( GPL-2+ LGPL-3+ ) BSD-2 ISC MIT Unicode-3.0 ZLIB"
SLOT="0"
KEYWORDS="~amd64"

BDEPEND="
	dev-build/cmake
	dev-build/make
	dev-libs/wayland
	dev-libs/wayland-protocols
	sys-devel/binutils
	virtual/pkgconfig
"
RDEPEND="
	dev-libs/wayland
	gui-libs/libdecor
	media-libs/libglvnd
	media-libs/vulkan-loader
	x11-libs/libX11
	x11-libs/libXcursor
	x11-libs/libXext
	x11-libs/libXfixes
	x11-libs/libXi
	x11-libs/libXrandr
	x11-libs/libXScrnSaver
	x11-libs/libXtst
	x11-libs/libxkbcommon
"
DEPEND="${RDEPEND}"

src_prepare() {
	default

	# The pinned git crates are supplied by the metal2vulkan distfile.
	local crate
	for crate in metal2vulkan metal2vulkan-runtime; do
		sed -i -e "/^${crate} = /c ${crate} = { path = \"../metal2vulkan-${METAL2VULKAN_COMMIT}/crates/${crate}\" }" \
			Cargo.toml || die
	done

	# The upstream nightly flags only control compiler parallelism.
	sed -i '/^\[unstable\]/,$d' .cargo/config.toml || die
}

src_compile() {
	cargo_env "${CARGO}" metadata --frozen --format-version 1 > /dev/null ||
		die "failed to resolve the pinned Cargo dependencies"
	cargo_env "${CARGO}" run --frozen -p xtask -- dist --platform vulkan \
		--profile "$(usex debug dev release)" --out "${T}/dist-vulkan" || die
}

src_test() {
	cargo_env "${CARGO}" test --frozen -p xtask dist || die
}

src_install() {
	local dist="${T}/dist-vulkan"
	dolib.a "${dist}/lib/libreims_vgpu.a"
	dolib.so "${dist}/lib/libreims_vgpu.so"
	doheader "${dist}/include/reims_vgpu.h"
	dobin "${dist}/bin/reims-vgpu-compile"

	sed -e "s|^libdir=.*$|libdir=\${prefix}/$(get_libdir)|" \
		"${dist}/lib/pkgconfig/reims-vgpu.pc" > "${T}/reims-vgpu.pc" || die
	insinto "/usr/$(get_libdir)/pkgconfig"
	doins "${T}/reims-vgpu.pc"

	dodoc -r "${dist}/share/doc/reims-vgpu/."
}
