{ ... }:
let
  skillsDir = ./../../profiles/ai-dev/skills;
  skillsSubdirs = builtins.readDir skillsDir;
  skillNames =
    skillsSubdirs
    |> builtins.attrNames
    |> builtins.concatMap (n: if skillsSubdirs.${n} == "directory" then [ n ] else [ ]);
in
{
  den.aspects.programs.provides.claude-code = {
    homeManager =
      {
        config,
        colors,
        inputs',
        lib,
        pkgs,
        ...
      }:
      let
        statusLineDeps = lib.makeBinPath [
          pkgs.bash
          pkgs.jq
          pkgs.git
          pkgs.coreutils
          pkgs.curl
          # The wrapped gh, so a work repo's PR lookups use its own account.
          config.programs.gh.package
        ];
        statusLinePalette = pkgs.writeText "claude-statusline-palette.scss" colors.palette.asScss;

        statusLine = pkgs.writeShellScript "claude-code-statusline" ''
          export PATH="${statusLineDeps}:$PATH"
          export CLAUDE_STATUSLINE_PALETTE="''${CLAUDE_STATUSLINE_PALETTE:-${statusLinePalette}}"
          ${builtins.readFile ./statusline.sh}
        '';

      in
      {
        programs.claude-code = {
          enable = true;
          # Force kitty image output: Claude Code (and prismantis) detect images
          # from env vars only, which bkpr's PTY hides. Overridable per shell.
          package = pkgs.symlinkJoin {
            name = "claude-code";
            paths = [ inputs'.llm-agents.packages.claude-code ];
            nativeBuildInputs = [ pkgs.makeWrapper ];
            postBuild = ''
              wrapProgram $out/bin/claude --set-default CLAUDE_CODE_FORCE_TERMINAL_IMAGES 1
            '';
          };
          enableMcpIntegration = true;

          settings = {
            permissions.defaultMode = "auto";
            effortLevel = "xhigh";
            tui = "fullscreen";
            # No co-author footer on commits, no "Generated with" line on PRs.
            attribution = {
              commit = "";
              pr = "";
            };
            hooks = { };
            extraKnownMarketplaces = {
              prismantis.source = {
                source = "github";
                repo = "NahumLitvin/prismantis";
              };
              effortless.source = {
                source = "github";
                repo = "HeyCubit/effortless";
              };
            };
            enabledPlugins = {
              "superpowers@claude-plugins-official" = true;
              "prismantis@prismantis" = true;
              "effortless@effortless" = true;
            };
            # All options: https://github.com/NahumLitvin/prismantis/blob/main/docs/configuration.md
            pluginConfigs."prismantis@prismantis".options = {
              theme = "catppuccin-mocha";
              promptStyle = "wide";
              codeStyle = "filled";
              headingStyle = "bold";
              clock = "24h";
              listMarker = "dash";
              # Drop the periodic "report an issue" hint injected into prompts.
              issueHint = false;
            };
            statusLine = {
              type = "command";
              command = "${statusLine}";
            };
          };
        };

        home.file =
          (
            skillNames
            |> map (name: {
              name = ".claude/skills/${name}";
              value.source = config.lib.file.mkOutOfStoreSymlink "${skillsDir}/${name}";
            })
            |> lib.listToAttrs
          )
          // {
            # Global instructions, symlinked out of the store so Claude can edit them in place.
            ".claude/CLAUDE.md".source =
              config.lib.file.mkOutOfStoreSymlink "${config.home.configDir}/modules/programs/claude-code/CLAUDE.md";
          };
      };
  };
}
