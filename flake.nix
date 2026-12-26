{
  description = "The Kurz programming language, with a language server";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    kurz = {
      url = "github:kurz-lang/kurz";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      kurz,
    }:
    let
      inherit (nixpkgs) lib;
      # The systems that Kurz has a compiler for, with its names for them
      systems = {
        x86_64-linux = "linux-x64";
        aarch64-linux = "linux-arm64";
        aarch64-darwin = "mac-arm64";
      };
      forEach = make: lib.mapAttrs (system: name: make nixpkgs.legacyPackages.${system} name) systems;
      version = "0.0.1";
      date = kurz.lastModifiedDate;
      kurzVersion = "0-unstable-${lib.substring 0 4 date}-${lib.substring 4 2 date}-${lib.substring 6 2 date}";

      # The compiler and the standard library. This is enough to find mistakes and to format, without the size of LLVM.
      compilerFor =
        pkgs: name:
        pkgs.stdenv.mkDerivation {
          pname = "kurz-compiler";
          version = kurzVersion;
          src = kurz;
          nativeBuildInputs = lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.autoPatchelfHook;
          dontBuild = true;
          dontStrip = true;
          installPhase = ''
            runHook preInstall
            install -Dm755 bin/kurz-${name} $out/libexec/kurz/kurz
            cp -r lib compiler $out/libexec/kurz/
            mkdir $out/bin
            ln -s $out/libexec/kurz/kurz $out/bin/kurz
            runHook postInstall
          '';
          meta = {
            description = "Compiler of the Kurz programming language";
            homepage = "https://github.com/kurz-lang/kurz";
            license = lib.licenses.mit;
            sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
            mainProgram = "kurz";
          };
        };

      # All of Kurz, with the LLVM and the Clang (in Zig) of nixpkgs
      kurzFor =
        pkgs: name:
        let
          compiler = compilerFor pkgs name;
          library = "libllvmlite${pkgs.stdenv.hostPlatform.extensions.sharedLibrary}";
        in
        pkgs.stdenv.mkDerivation {
          pname = "kurz";
          version = kurzVersion;
          dontUnpack = true;
          dontStrip = true;
          nativeBuildInputs = [
            pkgs.makeWrapper
          ]
          ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.autoPatchelfHook;
          # What programs load while they run, for tables and HTTPS
          runtimeDependencies = lib.optionals pkgs.stdenv.hostPlatform.isLinux [
            (lib.getLib pkgs.sqlite)
            (lib.getLib pkgs.libpq)
            (lib.getLib pkgs.openssl)
          ];
          # Kurz keeps machine code in its own folder, which cannot change here. So each user gets a folder with links.
          installPhase = ''
            runHook preInstall
            mkdir -p $out/bin
            cp -r ${compiler}/libexec $out/libexec
            chmod -R u+w $out/libexec
            home=$out/libexec/kurz
            mkdir -p $home/tools/llvm $home/tools/zig
            ln -s ${pkgs.python3Packages.llvmlite}/${pkgs.python3.sitePackages}/llvmlite/binding/${library} $home/tools/llvm/
            ln -s ${lib.getExe pkgs.zig_0_17} $home/tools/zig/zig
            makeWrapper $home/kurz $out/bin/kurz \
              --suffix PATH : ${
                lib.makeBinPath [
                  pkgs.coreutils
                  pkgs.curl
                  pkgs.git
                ]
              } \
              --run 'if [ -z "$KURZ_HOME" ]; then
                export KURZ_HOME="''${XDG_CACHE_HOME:-$HOME/.cache}/kurz/'$(basename $out)'"
                if [ ! -e "$KURZ_HOME/tools" ]; then
                  mkdir -p "$KURZ_HOME"
                  for part in lib compiler tools; do ln -sfn '$home'/$part "$KURZ_HOME/$part"; done
                fi
              fi'
            runHook postInstall
          '';
          doInstallCheck = true;
          installCheckPhase = ''
            runHook preInstallCheck
            export HOME=$NIX_BUILD_TOP
            cat > check.kurz <<'END'
            model Person:
                name: text
            people := table(":memory:", Person)
            people.add(Person("Ana"))
            print(people.all().map(.name).join(" "))
            END
            [ "$($out/bin/kurz run check.kurz)" = Ana ]
            $out/bin/kurz build check.kurz
            runHook postInstallCheck
          '';
          meta = compiler.meta // {
            description = "Small, readable programming language that compiles to fast native code";
            platforms = lib.attrNames systems;
          };
        };

      serverFor =
        pkgs: name:
        pkgs.stdenv.mkDerivation {
          pname = "kurz-lsp";
          inherit version;
          src = self;
          nativeBuildInputs = [
            pkgs.makeWrapper
            (kurzFor pkgs name)
          ]
          ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.autoPatchelfHook;
          buildPhase = ''
            runHook preBuild
            export HOME=$NIX_BUILD_TOP
            kurz build kurz-lsp.kurz
            runHook postBuild
          '';
          doCheck = true;
          checkPhase = ''
            runHook preCheck
            kurz test suggest.kurz
            runHook postCheck
          '';
          # The kurz in the PATH comes first, so that mistakes are those of the version that runs the programs
          installPhase = ''
            runHook preInstall
            install -Dm755 kurz-lsp $out/bin/kurz-lsp
            install -Dm644 LICENSE $out/share/licenses/kurz-lsp/LICENSE
            wrapProgram $out/bin/kurz-lsp --suffix PATH : ${compilerFor pkgs name}/bin
            runHook postInstall
          '';
          meta = {
            description = "Language server for the Kurz programming language";
            homepage = "https://github.com/first-uninteresting-username/kurz-lsp";
            license = lib.licenses.mit;
            mainProgram = "kurz-lsp";
            platforms = lib.attrNames systems;
          };
        };
    in
    {
      packages = forEach (
        pkgs: name: rec {
          default = kurz-lsp;
          kurz-lsp = serverFor pkgs name;
          kurz = kurzFor pkgs name;
          # The formatter of Kurz itself, as a command of its own
          kurz-format = pkgs.writeShellScriptBin "kurz-format" ''
            exec ${lib.getExe (compilerFor pkgs name)} format "$@"
          '';
        }
      );

      checks = self.packages;
    };
}
