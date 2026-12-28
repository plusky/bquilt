#!/usr/bin/env bash
set -euo pipefail

if (($# != 2)); then
	echo "Usage: bash packaging/linux.sh VERSION ARCHIVE.tar.gz" >&2
	exit 1
fi
version=$1
archive=$(realpath -e "$2")
[[ ! -e dist ]] || {
	echo "Move dist/ aside before packaging" >&2
	exit 1
}
(
	cd "${archive%/*}"
	sha256sum "${archive##*/}" | cmp - "$archive.sha256"
)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tar -xzf "$archive" -C "$work" --strip-components=1
[[ $("$work/bquilt" --version) == "bquilt $version" ]]

out="$work/dist"
mkdir "$out"
rpmbuild -bb packaging/bquilt.spec \
	--define "_topdir $work/build" --define "_sourcedir ${archive%/*}" \
	--define "bquilt_version $version"
rpm="bquilt-$version-1.$(uname -m).rpm"
mv "$work/build/RPMS/$(uname -m)/$rpm" "$out/"
[[ $(rpm -qp --qf '%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}.rpm' "$out/$rpm") == "$rpm" ]]
mkdir "$work/rpm"
rpm2cpio "$out/$rpm" | (cd "$work/rpm" && cpio -id --quiet)

arch=$(dpkg --print-architecture)
deb="bquilt_${version}-1_$arch.deb"
root="$work/debian"
install -Dm755 "$work/bquilt" "$root/usr/bin/bquilt"
ln -s bquilt "$root/usr/bin/quilt"
ln -s bquilt "$root/usr/bin/rapidquilt"
cp -r "$work/share" "$root/usr/"
gzip -n -9 "$root"/usr/share/man/man1/*.1
ln -s bquilt.1.gz "$root/usr/share/man/man1/quilt.1.gz"
ln -s bquilt-push.1.gz "$root/usr/share/man/man1/rapidquilt.1.gz"
install -Dm644 "$work/LICENSE" "$root/usr/share/doc/bquilt/copyright"
install -m644 "$work/README.md" "$root/usr/share/doc/bquilt/"
mkdir "$root/DEBIAN"
cat >"$root/DEBIAN/control" <<EOF
Package: bquilt
Version: $version-1
Architecture: $arch
Maintainer: Martin Pluskal <martin@pluskal.org>
Section: devel
Priority: optional
Homepage: https://github.com/plusky/bquilt
Depends: libc6 (>= 2.36), coreutils, diffutils, grep
Provides: quilt, rapidquilt
Conflicts: quilt, rapidquilt
Description: Manage quilt stacks and apply patch series in parallel
 bquilt implements GNU quilt commands and rapidquilt's parallel push
 in Blood without requiring either tool at runtime.
EOF
dpkg-deb --root-owner-group --build "$root" "$out/$deb"
[[ $(dpkg-deb -f "$out/$deb" Package) == bquilt ]]
[[ $(dpkg-deb -f "$out/$deb" Version) == "$version-1" ]]
[[ $(dpkg-deb -f "$out/$deb" Architecture) == "$arch" ]]
dpkg-deb -x "$out/$deb" "$work/deb"

for format in rpm deb; do
	prefix="$work/$format/usr"
	cmp "$work/bquilt" "$prefix/bin/bquilt"
	[[ $("$prefix/bin/bquilt" --version) == "bquilt $version" ]]
	[[ $(readlink "$prefix/bin/quilt") == bquilt ]]
	[[ $(readlink "$prefix/bin/rapidquilt") == bquilt ]]
	(
		export QUILTRC=-
		mkdir "$work/$format/stack"
		cd "$work/$format/stack"
		mkdir patches
		echo fix >series
		echo before >file
		printf '%s\n' '--- a/file' '+++ b/file' '@@ -1 +1 @@' '-before' '+after' >patches/fix
		"$prefix/bin/rapidquilt" push --dry-run -a
		[[ ! -e .pc ]]
		"$prefix/bin/quilt" push
		[[ $(<file) == after && $(<.pc/fix/file) == before ]]
		"$prefix/bin/quilt" pop
		[[ $(<file) == before ]]
	)
	for shell in bash-completion fish zsh; do
		diff -r "$work/share/$shell" "$prefix/share/$shell"
	done
	for page in "$work"/share/man/man1/*.1; do
		gzip -cdf "$prefix/share/man/man1/${page##*/}"* | cmp - "$page"
	done
	gzip -cd "$prefix/share/man/man1/quilt.1.gz" | cmp - "$work/share/man/man1/bquilt.1"
	gzip -cd "$prefix/share/man/man1/rapidquilt.1.gz" | cmp - "$work/share/man/man1/bquilt-push.1"
done
cp "$archive" "$archive.sha256" "$out/"
mv -T "$out" dist
cd dist
for asset in "$rpm" "$deb"; do
	sha256sum "$asset" >"$asset.sha256"
done
sha256sum -c ./*.sha256
