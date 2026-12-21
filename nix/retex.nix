{
  lib,
  rustPlatform,
  fetchCrate,
}:
rustPlatform.buildRustPackage rec {
  pname = "retex";
  version = "2.11.0";

  src = fetchCrate {
    inherit pname version;
    hash = "sha256-sGeOZJIlCHV+sNcpmSgvcTjsLor4U5zCxYf8wT4Os48=";
  };

  cargoHash = "sha256-6EacYOAvab0+AxcwOOqODhD4PzMYzk+lHwsU3nbOfZg=";
  doCheck = false; # the published crate does not ship the test fixtures

  meta = {
    description = "TeX engine in Rust, a drop-in replacement for lualatex";
    homepage = "https://gitlab.com/severin-lemaignan/retex";
    mainProgram = "retex";
  };
}
