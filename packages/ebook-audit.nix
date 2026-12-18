{
  writeShellApplication,
  python3,
  poppler-utils,
}:

# Flags ebooks that read badly (packages/ebook-audit.py); Shelfmark runs it on every download (system/books.nix).
writeShellApplication {
  name = "ebook-audit";
  runtimeInputs = [
    python3
    poppler-utils
  ];
  text = ''exec python3 -I ${./ebook-audit.py} "$@"'';
}
