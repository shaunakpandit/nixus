# Zed built from the fork github.com/shaunakpandit/zed (branch zsql, with the Database panel),
# compiled on the machine with nixpkgs' Zed recipe: the fork tracks the same Zed release.
# shortcut: builds locally (30-60 min per bump) because GitHub's macOS runners rarely pick up the
# fork's release job; switch back to the CI's Zed.app release once that builds reliably.
{
  zed-editor,
  fetchFromGitHub,
}:

zed-editor.overrideAttrs (old: {
  pname = "zed-zsql";

  src = fetchFromGitHub {
    owner = "shaunakpandit";
    repo = "zed";
    # zsql at "Merge pull request #12" (completion through sqls, built in).
    rev = "8dd51e4f4aa9793d06ba608b723360425234a6c2";
    hash = "sha256-Y2m8stXBkxRBUxmeJxvR+yDj7RXgeFiwoxgnO1VPdMg=";
  };

  # The fork adds crates (sqlx, redis), so its vendored dependencies differ from Zed's.
  cargoHash = "sha256-M6h94yxSv91x5rHjbxcKCuJ5timxspUzgFjM2IeMO4o=";

  # Zed's whole test suite takes hours on a laptop; the fork's CI runs the panel's tests.
  doCheck = false;

  postInstall = (old.postInstall or "") + ''
    ln -s zeditor $out/bin/zed
  '';

  meta = old.meta // {
    description = "Zed with a native SQL client (the zsql fork)";
    homepage = "https://github.com/shaunakpandit/zed";
    mainProgram = "zed";
  };
})
