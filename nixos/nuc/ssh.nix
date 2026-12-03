{
  inputs,
  config,
  username,
  hostname,
  pkgs,
  lib,
  sshPublicKeys,
  ...
}: {
  # Enable openSSH service
  services.openssh.enable = true;

  # Add authorized keys
  users.users.${username} = {
    openssh.authorizedKeys.keys = builtins.attrValues sshPublicKeys.users;
  };
  users.users.root = {
    openssh.authorizedKeys.keys = builtins.attrValues sshPublicKeys.users;
  };

  services.openssh.settings = {
    UseDns = false;           # Skip reverse DNS lookups
    PermitRootLogin = "yes";
    PasswordAuthentication = true;
  };
}
