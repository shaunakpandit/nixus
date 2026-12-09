# zsql, the SQL client extension for Zed from github.com/shaunakpandit/zed-db: zsql-lsp built
# from source, plus the extension (extension.toml and the release's extension.wasm) in
# share/zed-extension for home/zed.nix to link into Zed's extensions directory.
{
  lib,
  buildGoModule,
  fetchFromGitHub,
  fetchurl,
  sqls,
}:

buildGoModule (finalAttrs: {
  pname = "zed-db";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "shaunakpandit";
    repo = "zed-db";
    tag = "v${finalAttrs.version}";
    hash = lib.fakeHash;
  };

  # nixpkgs' rustc has no wasm32-wasip2 std, so take the release's build of this tag.
  wasm = fetchurl {
    url = "https://github.com/shaunakpandit/zed-db/releases/download/v${finalAttrs.version}/extension.wasm";
    hash = lib.fakeHash;
  };

  modRoot = "zsql-lsp";
  vendorHash = null;
  # The tests drive a real sqls.
  nativeCheckInputs = [ sqls ];

  postInstall = ''
    install -Dm644 ${finalAttrs.src}/extension.toml $out/share/zed-extension/extension.toml
    install -Dm644 ${finalAttrs.wasm} $out/share/zed-extension/extension.wasm
  '';

  meta = {
    description = "SQL client extension for Zed, built on sqls";
    homepage = "https://github.com/shaunakpandit/zed-db";
    mainProgram = "zsql-lsp";
    platforms = lib.platforms.unix;
  };
})
