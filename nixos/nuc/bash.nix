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
  programs.bash = {
    enable = true;

    shellAliases = {
      open = "${pkgs.xdg-utils}/bin/xdg-open";
      # navigation shortcuts
      ".." = "cd ..";
      "..." = "cd ../../";
      "...." = "cd ../../../";
      "....." = "cd ../../../../";

      cl = "clear";

      # ls
      ls = "${pkgs.eza}/bin/eza -g";
      ll = "${pkgs.eza}/bin/eza -lga";
      lr = "${pkgs.eza}/bin/eza -lga -snew";
      # ls="ls --color=auto";
      # ll="ls -alF";
      # la="ls -A";
      # l="ls -CF";

      grep = "grep --color=auto";

      fj = "fg";
      dn = "fg";
      n = "nvim";
      nv = "nvim";

      # git stuff
      gs = "${pkgs.git}/bin/git status";
      gba = "${pkgs.git}/bin/git branch -a";
      gd = "${pkgs.git}/bin/git diff";
      gds = "${pkgs.git}/bin/git diff --staged";
      gc = "${pkgs.git}/bin/git commit";
      gcs = "${pkgs.git}/bin/git commit --gpg-sign=\"Max Kivits\"";
      gf = "${pkgs.git}/bin/git fetch -p -t --all";
      gl = "${pkgs.git}/bin/git log --all --oneline --decorate --graph";
      glu = "${pkgs.git}/bin/git log --all --oneline --decorate --graph \"@{u}\"";
      glp = "${pkgs.git}/bin/git log -p";
      gp = "${pkgs.git}/bin/git push";
      gpa = "${pkgs.git}/bin/git remote | ${pkgs.findutils}/bin/xargs -I R ${pkgs.git}/bin/git push R";
      gpaf = "${pkgs.git}/bin/git remote | ${pkgs.findutils}/bin/xargs -I R ${pkgs.git}/bin/git push R --force-with-lease";
      grv = "${pkgs.git}/bin/git remote -v";
      gpf = "${pkgs.git}/bin/git push --force-with-lease";
      gau = "${pkgs.git}/bin/git add -u";
      gaa = "${pkgs.git}/bin/git add .";
      gcam = "${pkgs.git}/bin/git commit --amend --no-edit";
      gcams = "${pkgs.git}/bin/git commit --amend --no-edit --gpg-sign=\"Max Kivits\"";
      grc = "${pkgs.git}/bin/git rebase --continue";
      gr = "${pkgs.git}/bin/git rebase";
      gri = "${pkgs.git}/bin/git rebase -i";
      grs = "${pkgs.git}/bin/git rebase --gpg-sign=\"Max Kivits\"";
      gris = "${pkgs.git}/bin/git rebase -i --gpg-sign=\"Max Kivits\"";
      gru = "${pkgs.git}/bin/git reset \"@{u}\"";
      g- = "${pkgs.git}/bin/git switch -";

      # Cargo
      cb = "cargo build";
      cr = "cargo run";
      ct = "cargo test";

      # Zellij
      zml = "${pkgs.zellij}/bin/zellij list-sessions";
      zma = "${pkgs.zellij}/bin/zellij attach";
      zms = "${pkgs.zellij}/bin/zellij -s";

      ts = "${pkgs.tailscale}/bin/tailscale status";
    };
  };

  programs.zoxide = {
    enable = true;
  };
  programs.fzf.fuzzyCompletion = false;
  programs.direnv.enableBashIntegration = true;
}
