# Joins Firefox prefs files (autoconfig, the wrapper's mozilla.cfg) for a browser built on stock
# Firefox, and fails the build if they call anything stock autoconfig lacks: such a browser stops
# at startup with "Failed to read the configuration file".
{
  lib,
  nodejs,
  runCommand,
  writeText,
  ...
}:
{
  name,
  files,
  # LibreWolf's cfg calls setEnv, which only LibreWolf's patched autoconfig defines. Its two
  # variables tune LibreWolf's crash reporter, so elsewhere a no-op loses nothing.
  stub ? true,
}:
let
  # Stock autoconfig's functions: extensions/pref/autoconfig/src/prefcalls.js in Firefox.
  api = [
    "pref"
    "defaultPref"
    "lockPref"
    "unlockPref"
    "getPref"
    "clearPref"
    "getPrefBranch"
    "displayError"
    "getenv"
    "setLDAPVersion"
    "getLDAPAttributes"
    "getLDAPValue"
  ];
  validate = writeText "validate-autoconfig.js" ''
    const api = ${builtins.toJSON api};
    try {
      new Function(...api, require("fs").readFileSync(process.argv[2], "utf8"))(...api.map(() => () => {}));
    } catch (error) {
      console.error(`${name}: ''${error}. Stock Firefox's autoconfig has only ''${api.join(", ")}; stub or drop the call in packages/autoconfig.nix.`);
      process.exit(1);
    }
  '';
in
runCommand "${name}-prefs.cfg" { nativeBuildInputs = [ nodejs ]; } ''
  ${lib.optionalString stub "echo 'function setEnv() {}' > $out"}
  cat ${toString files} >> $out
  node ${validate} $out
''
