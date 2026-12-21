# Only the formatter behind `texres fmt` (the tex-format crate, std only).
# The release binary is ~760 MB because it embeds a texmf tree the formatter never reads.
{
  lib,
  stdenv,
  fetchgit,
  rustc,
}:
stdenv.mkDerivation rec {
  pname = "texres";
  version = "0.7.10";

  src = fetchgit {
    url = "https://github.com/leoliu0/texres.git";
    rev = "v${version}";
    sparseCheckout = ["crates/tex-format/src"];
    hash = "sha256-vflaE7sl7EyFeEM0G6SKymATqI/0WHpTDwRdn2BZVfw=";
  };

  nativeBuildInputs = [rustc];

  # Keeps the `texres fmt ...` command line, so conform's config stays as is.
  buildPhase = ''
    rustc --edition 2021 -O --crate-type rlib --crate-name tex_format crates/tex-format/src/lib.rs -o libtex_format.rlib
    cat > main.rs <<'EOF'
    fn main() {
        let mut args: Vec<String> = std::env::args().skip(1).collect();
        if args.first().map(String::as_str) != Some("fmt") {
            eprintln!("usage: texres fmt [options] [FILE|DIR ...] (only fmt is built)");
            std::process::exit(2);
        }
        args.remove(0);
        std::process::exit(tex_format::cli::run(&args));
    }
    EOF
    rustc --edition 2021 -O main.rs --extern tex_format=libtex_format.rlib -L . -o texres
  '';

  installPhase = "install -Dm755 texres $out/bin/texres";

  meta = {
    description = "LaTeX source formatter from texres (texres fmt only)";
    homepage = "https://github.com/leoliu0/texres";
    license = with lib.licenses; [mit asl20];
    mainProgram = "texres";
  };
}
