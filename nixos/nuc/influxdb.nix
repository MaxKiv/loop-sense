{ self, inputs, config, username, hostname, pkgs, lib, sshPublicKeys, composePath, ... }:
let
  # Pre-fetch the InfluxDB 3 Core image into the Nix store.
  influxdbImage = pkgs.dockerTools.pullImage {
    imageName = "influxdb";
    imageDigest = "sha256:f8cd424eff20b584ce41b1ee72959261c4d1b700d2a97c0d21ff1b173b9b1b81";
    sha256 = "sha256-9LIuLfEwMz4fCx9bC+xgBj19ZfxgzBmZgdVra4Hq41k=";
    finalImageName = "influxdb";
    finalImageTag = "3-core";
  };

  # Pre-fetch the Alpine image used for init-db-volume
  alpineImage = pkgs.dockerTools.pullImage {
    imageName = "alpine";
    imageDigest = "sha256:21dc6063fd678b478f57c0e13f47560d0ea4eeba26dfc947b2a4f81f686b9f45";
    sha256 = "sha256-Kk+Fdk1HRzYnffFY0TxH0mvDRv9Sd8jP8ytMeexFLLo=";
    finalImageName = "alpine";
    finalImageTag = "3.21.0";
  };

  tokenPath = self + "/nixos/nuc/admin-token.json";
in
{
  # Systemd unit to autorun docker compose on startup
  systemd.services.influxdb-stack = {
    description = "InfluxDB3 stack via Docker Compose";
    after = [ "network-online.target" "docker.service" ];
    wants = [ "network-online.target" ];
    requires = [ "docker.service" ];
    bindsTo = [ "docker.service" ];
    wantedBy = [ "multi-user.target" ];

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      WorkingDirectory = "/etc/influxdb";
      # Load the pre-fetched image, then start the compose stack
      ExecStart = pkgs.writeShellScript "start-influxdb-stack" ''
        set -euo pipefail
        ${pkgs.docker}/bin/docker load -i ${influxdbImage}
        ${pkgs.docker}/bin/docker load -i ${alpineImage}
        ${pkgs.docker-compose}/bin/docker-compose up -d
      '';
      ExecStop = "${pkgs.docker-compose}/bin/docker-compose down";
      TimeoutStartSec = 0;
    };
  };

  # Copy the docker compose file to the nuc during system build
  environment.etc."influxdb3/compose.yml" = {
    source = composePath;
    mode = "0644";
  };

  environment.etc."influxdb3/admin-token.json" = {
    source = tokenPath;
    mode = "0644";
  };
}
