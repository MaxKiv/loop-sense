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
  heart-os-pkg =
    inputs.heart-os.packages.${pkgs.system}.default;
in {
  # Enable nginx service to serve the built React application
  services.nginx = {
    enable = true;

    virtualHosts."heart-os" = {
      serverName = "heart-os";
      default = true;
      root = "${heart-os-pkg}";

      locations."/" = {
        extraConfig = ''
          try_files $uri $uri/ /index.html;
        '';
      };

      # API: proxy same-origin /api/* to the backend listening on loopback :8000.
      # The trailing slash on both the location and proxyPass strips "/api/"
      # before forwarding (e.g. /api/heartbeat -> /heartbeat).
      # `^~` prevents the regex asset rule below from matching /api/*.js.
      locations."^~ /api/" = {
        proxyPass = "http://127.0.0.1:8000/";
        proxyWebsockets = true; # WebSocket telemetry (/api/ws/measurements)
        extraConfig = ''
          proxy_set_header Host              $host;
          proxy_set_header X-Real-IP         $remote_addr;
          proxy_set_header X-Forwarded-For   $proxy_add_x_forwarded_for;
          proxy_set_header X-Forwarded-Proto $scheme;

          # Long-lived WebSocket and MJPEG streams
          proxy_buffering off;
          proxy_read_timeout 3600s;
        '';
      };

      locations."~* \.(js|css|png|jpg|jpeg|gif|ico|svg|woff|woff2|ttf|eot)$" = {
        extraConfig = ''
          expires 1y;
          add_header Cache-Control "public, immutable";
        '';
      };
    };
  };
}

