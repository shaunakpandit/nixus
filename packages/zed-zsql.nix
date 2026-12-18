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
  # The fork's Zed release, which can trail nixpkgs' recipe; the version check compares against it.
  version = "1.30.2";

  src = fetchFromGitHub {
    owner = "shaunakpandit";
    repo = "zed";
    # zsql at "Merge pull request #17" (run marks, cell selection and copy, JSON pane, CSV export).
    rev = "400380c52487d7a26c697a886fd6bf6c91ee81b4";
    hash = "sha256-lMYT2PwK3fOetVanB3kh+lC8d5uGF7ScjQo28BlQRUE=";
  };

  # The fork adds crates (sqlx, redis), so its vendored dependencies differ from Zed's.
  cargoHash = "sha256-qp3ZowHIfdymsIA/YhSjPz77VL6JuorPL+HC0lOWuaU=";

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
