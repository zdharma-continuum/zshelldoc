# syntax=docker/dockerfile:1

FROM alpine:3.25.1 AS build
RUN apk add --no-cache gcc graphviz make musl-dev ncurses-dev
# the documents hold code as zsh prints it, and comments from the functions that zsh ships.
# the zsh package of Alpine is older and lacks many of these functions
ADD --checksum=sha256:460a07591097aab196da8befad6941e9495bd8412d1470e2fc3fac6b74d40c26 \
    https://downloads.sourceforge.net/project/zsh/zsh/5.9.3/zsh-5.9.3.tar.xz /tmp/zsh.tar.xz
WORKDIR /src/zsh
RUN tar -xJf /tmp/zsh.tar.xz --strip-components=1 && \
    ./configure --enable-multibyte --enable-unicode9 --with-tcsetpgrp && \
    make -j"$(nproc)" && \
    make install.bin install.modules install.fns DESTDIR=/out
WORKDIR /src/zsd
COPY . .
RUN make && make install prefix=/out/usr/local
# dot and the plugins for the layout and SVG. the package also brings 60 MB for fonts and X11
WORKDIR /out/usr/lib/graphviz
RUN cp -P /usr/lib/graphviz/libgvplugin_core.so* /usr/lib/graphviz/libgvplugin_dot_layout.so* . && \
    cp -P /usr/lib/libcdt.so.* /usr/lib/libcgraph.so.* /usr/lib/libgvc.so.* /usr/lib/libpathplan.so.* \
        /usr/lib/libxdot.so.* .. && \
    mkdir ../../bin && cp /usr/bin/dot ../../bin/ && \
    GVBINDIR=$PWD dot -c

FROM alpine:3.25.1
# tzdata: the pages and the PDF hold local times, set with -e TZ
# logger: Asciidoctor loads it but does not declare it, and the ruby package lacks it
RUN apk add --no-cache libexpat ncurses-libs ruby=~4.0 tzdata && \
    gem install --no-document \
        logger:1.7.0 rexml:3.4.4 asciidoctor:2.0.26 asciidoctor-pdf:2.3.28 asciidoctor-diagram:3.2.1 && \
    rm -rf "$(gem env gemdir)/cache" && \
    mkdir -m 1777 /work
ENV LANG=C.UTF-8
COPY --from=build /out/usr/ /usr/
# a Docker Desktop mount can lose text when a file is appended to or written again, and zsd
# does both. build in /tmp, then write every file to the mount once, under a new name
COPY --chmod=755 <<'EOF' /usr/local/bin/zsd-container
#!/bin/sh
dir=$PWD
# fail before the work: [ -w ] says yes on a read-only mount
new=$(mktemp -d "$dir/.zsdoc.XXXXXX" 2>/dev/null) || {
    echo "Error: cannot write to $dir, run the container with --user \"\$(id -u):\$(id -g)\"" >&2
    exit 1
}
# process 1 ignores a signal without a trap, and sh runs a trap during "wait", not during a command
trap 'rm -rf "$new"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
tmp=$(mktemp -d) || exit 1
for f in * .[!.]* ..?*; do
    [ "$f" = zsdoc ] || [ ! -e "$f" ] || ln -s "$dir/$f" "$tmp/" || exit 1
done
# documents of earlier runs stay
[ ! -d zsdoc ] || cp -Rp zsdoc "$tmp/" || exit 1
cd "$tmp" || exit 1
zsd "$@" &
wait $!
ret=$?
# above 128: stopped by a signal
[ -d zsdoc ] && [ $ret -le 128 ] || exit $ret
trap '' INT TERM
cp -Rp zsdoc "$new/" || exit 1
# rename, then delete: a mount at zsdoc or a file of another user fails here and loses nothing
if [ -e "$dir/zsdoc" ] && ! mv "$dir/zsdoc" "$new/old"; then
    echo "Error: cannot replace $dir/zsdoc" >&2
    exit 1
fi
mv "$new/zsdoc" "$dir/" || {
    [ ! -e "$new/old" ] || mv "$new/old" "$dir/zsdoc"
    exit 1
}
exit $ret
EOF
USER 1000:1000
WORKDIR /work
ENTRYPOINT ["zsd-container"]
