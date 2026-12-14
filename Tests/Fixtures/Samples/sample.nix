# A small Nix expression, enough of the language to colour.
{ lib, stdenv, fetchFromGitHub }:

stdenv.mkDerivation rec {
  pname = "spacebar";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "arcasilesgroup";
    repo = pname;
    rev = "v${version}";
    hash = lib.fakeHash;
  };

  meta = with lib; {
    description = "Native Quick Look previews for code";
    license = licenses.asl20;
    platforms = platforms.darwin;
  };
}
