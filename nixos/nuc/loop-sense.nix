{
  inputs,
  config,
  username,
  hostname,
  pkgs,
  lib,
  sshPublicKeys,
  ...
}: let
  # Resolve the flake package for the current system
  loop-sense-pkg =
    inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.default;
in {
  # Systemd service to run the Loop Sense application
  systemd.services.loop-sense = {
    description = "Loop Sense Heart Pump Control Application";
    after = ["network-online.target"];
    wants = ["network-online.target"];
    wantedBy = ["multi-user.target"];
    environment = config.environment.sessionVariables; # pass all env

    serviceConfig = {
      Type = "simple";
      ExecStart = "${loop-sense-pkg}/bin/loop_sense";
      Restart = "always";
      RestartSec = "10s";

      # run as root user
      User = "root";
      Group = "root";

      # Environment variables (if needed)
      Environment = "RUST_LOG=warn";

      # WorkingDirectory = "/root/loop_sense";
    };
  };

  system.extraDependencies = [
    inputs.self.devShells.${pkgs.stdenv.hostPlatform.system}.default # devshell store paths, only works for host = client arch!
  ];
}
