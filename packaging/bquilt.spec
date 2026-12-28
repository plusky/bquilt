# The release archive already contains the tested native executable.
%global debug_package %{nil}
%global _build_id_links none
%undefine __brp_strip_comment_note
%ifarch aarch64
%global archive_arch arm64
%else
%global archive_arch x86_64
%endif

Name:           bquilt
Version:        %{bquilt_version}
Release:        1
Summary:        Manage quilt stacks and apply patch series in parallel
License:        MIT
Group:          Development/Tools/Version Control
URL:            https://github.com/plusky/bquilt
Source0:        %{name}-%{version}-linux-%{archive_arch}.tar.gz
Packager:       Martin Pluskal <martin@pluskal.org>
Requires:       coreutils
Requires:       diffutils
Requires:       grep
Provides:       quilt
Provides:       rapidquilt
Conflicts:      quilt
Conflicts:      rapidquilt
ExclusiveArch:  aarch64 x86_64

%description
bquilt implements GNU quilt commands and rapidquilt's parallel push
in Blood. It can edit reversible stacks or apply large patch series
without installing either reference tool.

%prep
%setup -q -n %{name}-%{version}-linux-%{archive_arch}

%install
install -Dm755 bquilt %{buildroot}%{_bindir}/bquilt
ln -s bquilt %{buildroot}%{_bindir}/quilt
ln -s bquilt %{buildroot}%{_bindir}/rapidquilt
cp -r share %{buildroot}%{_datadir}
cd %{buildroot}%{_mandir}/man1
gzip -n -9 *.1
ln -s bquilt.1.gz quilt.1.gz
ln -s bquilt-push.1.gz rapidquilt.1.gz

%files
%license LICENSE
%doc README.md
%{_bindir}/bquilt
%{_bindir}/quilt
%{_bindir}/rapidquilt
%{_mandir}/man1/bquilt*.1*
%{_mandir}/man1/quilt.1*
%{_mandir}/man1/rapidquilt.1*
%dir %{_datadir}/bash-completion
%dir %{_datadir}/bash-completion/completions
%{_datadir}/bash-completion/completions/bquilt
%dir %{_datadir}/fish
%dir %{_datadir}/fish/vendor_completions.d
%{_datadir}/fish/vendor_completions.d/bquilt.fish
%dir %{_datadir}/zsh
%dir %{_datadir}/zsh/site-functions
%{_datadir}/zsh/site-functions/_bquilt

%changelog
* Mon Dec 28 2026 Martin Pluskal <martin@pluskal.org> - 0.1.0-1
- Initial Linux release with quilt and rapidquilt command names.
