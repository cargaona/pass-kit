{
  description = "Rofi-driven, Wayland-native toolkit for pass (password-store)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    { self, nixpkgs, flake-utils }:
    let
      # The subcommands installed as individually-bindable binaries. The
      # dispatcher `pass-menu` is added on top of these.
      subcommands = [
        "copy"
        "type"
        "generate"
        "otp"
        "sync"
        "remove"
        "move"
        "qr"
      ];

      # Runtime binaries the scripts shell out to. `zbarimg` ships in `zbar`,
      # `notify-send` in `libnotify`, `pass` needs the `pass-otp` extension, and
      # rofi-launched GPG decryption needs a *graphical* pinentry (no tty).
      runtimeDeps =
        pkgs: with pkgs; [
          (pass.withExtensions (exts: [ exts.pass-otp ]))
          rofi
          dotool
          wtype
          libnotify
          git
          grim
          slurp
          zbar
          pinentry-gnome3
          coreutils
          findutils
          gnused
          gnugrep
        ];

      mkPackage =
        pkgs:
        let
          desktopItems = [
            (pkgs.makeDesktopItem {
              name = "pass-menu";
              desktopName = "Pass Toolkit";
              comment = "Rofi front-end for pass: copy, type, generate, OTP, sync";
              exec = "pass-menu";
              icon = "dialog-password";
              terminal = false;
              categories = [ "Utility" "Security" ];
              keywords = [ "pass" "password" "otp" "totp" "2fa" "rofi" ];
            })
            (pkgs.makeDesktopItem {
              name = "pass-menu-qr";
              desktopName = "Pass QR OTP Capture";
              comment = "Capture a QR otpauth:// code from screen into pass-otp";
              exec = "pass-menu-qr";
              icon = "network-vpn";
              terminal = false;
              categories = [ "Utility" "Security" ];
              keywords = [ "qr" "otp" "totp" "pass" "2fa" "authenticator" ];
            })
          ];
        in
        pkgs.stdenvNoCC.mkDerivation {
          pname = "pass-toolkit";
          version = "1.0.0";

          src = ./.;

          nativeBuildInputs = [ pkgs.makeWrapper ];

          dontBuild = true;
          dontConfigure = true;

          installPhase = ''
            runHook preInstall

            libexec="$out/libexec/pass-toolkit"
            install -Dm644 lib/common.sh "$libexec/lib/common.sh"

            # Install the raw scripts into libexec, then create wrapped launchers
            # in $out/bin that carry the runtime PATH and point at the shared lib.
            wrapArgs=(
              --prefix PATH : ${pkgs.lib.makeBinPath (runtimeDeps pkgs)}
              --set PASS_TOOLKIT_LIB "$libexec/lib"
            )

            for script in pass-menu ${pkgs.lib.concatMapStringsSep " " (s: "pass-menu-${s}") subcommands}; do
              install -Dm755 "bin/$script" "$libexec/$script"
              makeWrapper "$libexec/$script" "$out/bin/$script" "''${wrapArgs[@]}"
            done

            ${pkgs.lib.concatMapStringsSep "\n" (item: ''
              install -Dm644 ${item}/share/applications/*.desktop -t "$out/share/applications"
            '') desktopItems}

            runHook postInstall
          '';

          meta = with pkgs.lib; {
            description = "Rofi-driven, Wayland-native toolkit for pass";
            license = licenses.mit;
            platforms = platforms.linux;
            mainProgram = "pass-menu";
          };
        };

      # Shared module implementation for both NixOS and Home Manager.
      mkModule =
        { installList }:
        { config, lib, pkgs, ... }:
        let
          cfg = config.programs.pass-toolkit;
        in
        {
          options.programs.pass-toolkit = {
            enable = lib.mkEnableOption "the pass-toolkit rofi front-end for pass";

            installRuntimeDeps = lib.mkOption {
              type = lib.types.bool;
              default = true;
              description = ''
                Whether to also install the runtime dependencies (rofi, dotool,
                grim, slurp, zbar, pass-otp, libnotify, git, pinentry-gnome3)
                system/user-wide. The wrapped binaries already have them on their
                PATH, so this is only useful if you want the tools available
                interactively too. Note: a graphical pinentry is required for
                rofi-launched GPG decryption.
              '';
            };

            package = lib.mkOption {
              type = lib.types.package;
              default = self.packages.${pkgs.system}.default;
              defaultText = lib.literalExpression "pass-toolkit flake package";
              description = "The pass-toolkit package to use.";
            };
          };

          config = lib.mkIf cfg.enable (
            installList {
              packages =
                [ cfg.package ]
                ++ lib.optionals cfg.installRuntimeDeps (runtimeDeps pkgs);
            }
          );
        };
    in
    flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" ]
      (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          packages.default = mkPackage pkgs;
          packages.pass-toolkit = self.packages.${system}.default;

          apps.default = flake-utils.lib.mkApp {
            drv = self.packages.${system}.default;
            name = "pass-menu";
          };
          apps.qr = flake-utils.lib.mkApp {
            drv = self.packages.${system}.default;
            name = "pass-menu-qr";
          };

          devShells.default = pkgs.mkShell {
            packages = (runtimeDeps pkgs) ++ [ pkgs.shellcheck ];
          };

          formatter = pkgs.nixpkgs-fmt;
        }
      )
    // {
      nixosModules.default = mkModule {
        installList = { packages }: { environment.systemPackages = packages; };
      };
      nixosModules.pass-toolkit = self.nixosModules.default;

      homeManagerModules.default = mkModule {
        installList = { packages }: { home.packages = packages; };
      };
      homeManagerModules.pass-toolkit = self.homeManagerModules.default;
    };
}
