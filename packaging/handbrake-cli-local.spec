# HandBrakeCLI built from upstream sources with HandBrake's own bundled libraries
# (SVT-AV1 4.3.1 for 1.12.0), installed into /usr/local so it is found before the
# RPM Fusion package's /usr/bin/HandBrakeCLI. Remove this package to go back.
# The build downloads HandBrake's contribs, so rpmbuild needs network access.

%global debug_package %{nil}
%undefine _auto_set_build_flags
# -flto=auto (from the CFLAGS that /etc/profile.d/sh.local exports on rig2) breaks the link
# of HandBrake's ffmpeg (undefined mmx_ff), so the build ignores the environment's flags
%global _lto_cflags %{nil}
%global _prefix /usr/local

Name:           handbrake-cli-local
Version:        1.12.0
Release:        1%{?dist}
Summary:        HandBrakeCLI %{version} with bundled libraries (SVT-AV1 4.3.1) in /usr/local
License:        GPL-2.0-only
URL:            https://handbrake.fr/
Source0:        https://github.com/HandBrake/HandBrake/releases/download/%{version}/HandBrake-%{version}-source.tar.bz2

BuildRequires:  autoconf automake bzip2 cmake gcc gcc-c++ git libtool m4 make meson nasm ninja-build patch python3 tar xz
BuildRequires:  fontconfig-devel freetype-devel fribidi-devel harfbuzz-devel jansson-devel lame-devel
BuildRequires:  libass-devel libdrm-devel libogg-devel libsamplerate-devel libtheora-devel libvorbis-devel
BuildRequires:  libvpx-devel libxml2-devel numactl-devel opus-devel speex-devel turbojpeg-devel
BuildRequires:  x264-devel xz-devel zlib-devel libva-devel

%description
HandBrakeCLI built from the upstream release with the libraries HandBrake bundles,
so it uses SVT-AV1 4.3.1 instead of the system's 3.1.2. CLI only, installed as
/usr/local/bin/HandBrakeCLI.

%prep
%autosetup -n HandBrake-%{version}

%build
unset CFLAGS CXXFLAGS LDFLAGS
./configure --prefix=%{_prefix} --disable-gtk --lto=off --launch-jobs=%{_smp_build_ncpus} --launch

%install
make -C build install DESTDIR=%{buildroot}

%files
%license COPYING
/usr/local/bin/HandBrakeCLI

%changelog
* Mon Dec 28 2026 Copilot <223556219+Copilot@users.noreply.github.com> - 1.12.0-1
- First build: upstream 1.12.0, bundled SVT-AV1 4.3.1, CLI only, /usr/local
