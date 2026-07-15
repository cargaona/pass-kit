{
  description = "Screenshot a QR code containing an otpauth:// URI and store it via `pass otp`";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    { self, nixpkgs, flake-utils }:
    let
      # Runtime binaries the script shells out to. `zbarimg` ships in `zbar`,
      # `notify-send` in `libnotify`, and `pass` needs the `pass-otp` extension.
      runtimeDeps =
        pkgs: with pkgs; [
          grim
          slurp
          zbar
          rofi
          (pass.withExtensions (exts: [ exts.pass-otp ]))
          libnotify
          coreutils
          findutils
          gnused
        ];

      mkPackage =
        pkgs:
        let
          desktopItem = pkgs.makeDesktopItem {
            name = "qr-otp-capture";
            desktopName = "QR OTP Capture";
            comment = "Capture a QR otpauth:// code from screen into pass-otp";
            exec = "qr-otp-capture";
            icon = "network-vpn";
            terminal = false;
            categories = [ "Utility" "Security" ];
            keywords = [ "qr" "otp" "totp" "pass" "2fa" "mfa" "authenticator" ];
          };
        in
        pkgs.stdenvNoCC.mkDerivation {
          pname = "qr-otp-capture";
          version = "1.0.0";

          src = ./.;

          nativeBuildInputs = [ pkgs.makeWrapper ];

          dontBuild = true;
          dontConfigure = true;

          installPhase = ''
            runHook preInstall

            install -Dm755 qr-otp-capture.sh "$out/bin/qr-otp-capture"
            wrapProgram "$out/bin/qr-otp-capture" \
              --prefix PATH : ${pkgs.lib.makeBinPath (runtimeDeps pkgs)}

            install -Dm644 ${desktopItem}/share/applications/qr-otp-capture.desktop \
              "$out/share/applications/qr-otp-capture.desktop"

            runHook postInstall
          '';

          meta = with pkgs.lib; {
            description = "Capture a QR otpauth:// code from screen into pass-otp";
            license = licenses.mit;
            platforms = platforms.linux;
            mainProgram = "qr-otp-capture";
          };
        };

      # Shared module implementation for both NixOS and Home Manager.
      mkModule =
        { installList }:
        { config, lib, pkgs, ... }:
        let
          cfg = config.programs.qr-otp-capture;
        in
        {
          options.programs.qr-otp-capture = {
            enable = lib.mkEnableOption "the qr-otp-capture QR-to-pass-otp tool";

            installRuntimeDeps = lib.mkOption {
              type = lib.types.bool;
              default = true;
              description = ''
                Whether to also install the runtime dependencies
                (grim, slurp, zbar, rofi, pass-otp, libnotify) system/user-wide.
                The wrapped binary already has them on its PATH, so this is only
                useful if you want the tools available interactively too.
              '';
            };

            package = lib.mkOption {
              type = lib.types.package;
              default = self.packages.${pkgs.system}.default;
              defaultText = lib.literalExpression "qr-otp-capture flake package";
              description = "The qr-otp-capture package to use.";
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
    flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" ] (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
      in
      {
        packages.default = mkPackage pkgs;

        apps.default = flake-utils.lib.mkApp {
          drv = self.packages.${system}.default;
          name = "qr-otp-capture";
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
      nixosModules.qr-otp-capture = self.nixosModules.default;

      homeManagerModules.default = mkModule {
        installList = { packages }: { home.packages = packages; };
      };
      homeManagerModules.qr-otp-capture = self.homeManagerModules.default;
    };
}
