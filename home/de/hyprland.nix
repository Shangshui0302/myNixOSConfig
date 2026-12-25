{
  config,
  pkgs,
  inputs,
  ...
}:

let
  hyprctlFishCompletion = pkgs.runCommand "hyprctl-fish-completion" { } ''
        {
          cat <<'EOF'
        complete -c hyprctl -f
        complete -c hyprctl -s j -d "Output in JSON"
        complete -c hyprctl -s r -d "Refresh state after issuing command"
        complete -c hyprctl -l batch -d "Execute batch of commands separated by ;"
        complete -c hyprctl -s i -l instance -d "Use a specific Hyprland instance" -x
        complete -c hyprctl -s q -l quiet -d "Disable output"
    EOF
          { ${pkgs.hyprland}/bin/hyprctl --help 2>&1 || true; } |
            awk '
              /^commands:/ { in_commands = 1; next }
              /^flags:/ { in_commands = 0 }
              in_commands && /^    [a-z]/ {
                print "complete -c hyprctl -n \"__fish_use_subcommand\" -a " $1
              }
            '
        } > "$out"
  '';

  scrolloverview = import ../../local-deriv/hyprland-scroll-overview.nix {
    inherit pkgs;
    src = inputs.scrolloverview-src;
  };
  swappyWithOriginalDirectory =
    let
      swappyWrapper = pkgs.writeShellScriptBin "swappy" ''
        set -e

        input=""
        need_file=false
        for arg in "$@"; do
          if [ "$need_file" = true ]; then
            input="$arg"
            need_file=false
            continue
          fi
          case "$arg" in
            -f|--file) need_file=true ;;
            -f=*|--file=*) input="''${arg#*=}" ;;
          esac
        done

        if [ -z "$input" ] || [ "$input" = "-" ]; then
          exec ${pkgs.swappy}/bin/swappy "$@"
        fi

        config_home="''${XDG_CONFIG_HOME:-$HOME/.config}"
        input_dir=$(${pkgs.coreutils}/bin/dirname -- "$input")
        input_dir=$(${pkgs.coreutils}/bin/realpath -- "$input_dir")
        swappy_config_home=$(${pkgs.coreutils}/bin/mktemp -d)
        trap '${pkgs.coreutils}/bin/rm -rf "$swappy_config_home"' EXIT
        shopt -s dotglob nullglob
        for entry in "$config_home"/*; do
          [ "''${entry##*/}" = swappy ] || ${pkgs.coreutils}/bin/ln -s "$entry" "$swappy_config_home/"
        done
        shopt -u dotglob nullglob
        mkdir -p "$swappy_config_home/swappy"
        ${pkgs.gnused}/bin/sed "s|^save_dir=.*|save_dir=$input_dir|" "$config_home/swappy/config" > "$swappy_config_home/swappy/config"
        XDG_CONFIG_HOME="$swappy_config_home" ${pkgs.swappy}/bin/swappy "$@"
      '';
    in
    pkgs.symlinkJoin {
      name = "swappy-with-original-directory";
      paths = [ pkgs.swappy ];
      postBuild = ''
        rm "$out/bin/swappy"
        ln -s ${swappyWrapper}/bin/swappy "$out/bin/swappy"
      '';
    };
  touchpadToggle = pkgs.writeShellScriptBin "toggle-touchpad" ''
    set -eu

    device="uniw0001:00-093a:0255-touchpad"
    # ponytail: runtime state is minimal; external device toggles can desync it;
    # replace with a compositor state query if Hyprland exposes one.
    state="''${XDG_RUNTIME_DIR:-/tmp}/mechrevo-touchpad-enabled"
    enabled=true
    if [ -r "$state" ]; then
      enabled=$(cat "$state")
    fi

    if [ "$enabled" = true ]; then
      ${pkgs.hyprland}/bin/hyprctl eval "hl.device({ name = '$device', enabled = false })" >/dev/null
      printf '%s\n' false > "$state"
    else
      ${pkgs.hyprland}/bin/hyprctl eval "hl.device({ name = '$device', enabled = true })" >/dev/null
      printf '%s\n' true > "$state"
    fi
  '';
in
{
  xdg.configFile."swappy/config".text = ''
    [Default]
    save_dir=$HOME/Pictures
  '';

  home.packages = with pkgs; [
    kitty # Hyprland 安全模式（--safe-mode）默认 SUPER+Q 终端
    grim
    slurp
    wl-clipboard
    grimblast
    swappyWithOriginalDirectory
    wdisplays
    touchpadToggle
    (pkgs.writeShellScriptBin "screenshot" ''
      dir="$HOME/Pictures/Screenshots/$(date +%Y-%m)"
      mkdir -p "$dir"
      case "$1" in
        area)
          tmp=$(mktemp /tmp/screenshot-XXXXXX.png)
          swappy_config_home=$(mktemp -d)
          trap 'rm -f "$tmp"; rm -rf "$swappy_config_home"' EXIT
          config_home="''${XDG_CONFIG_HOME:-$HOME/.config}"
          shopt -s dotglob nullglob
          for entry in "$config_home"/*; do
            [ "''${entry##*/}" = swappy ] || ln -s "$entry" "$swappy_config_home/"
          done
          shopt -u dotglob nullglob
          mkdir -p "$swappy_config_home/swappy"
          sed "s|^save_dir=.*|save_dir=$dir|" "$config_home/swappy/config" > "$swappy_config_home/swappy/config"
          ${pkgs.grimblast}/bin/grimblast save area "$tmp" || exit 1
          XDG_CONFIG_HOME="$swappy_config_home" ${pkgs.swappy}/bin/swappy -f "$tmp"
          file="$dir/$(date +%Y-%m-%d-%H%M%S).png"
          cp "$tmp" "$file"
          ${pkgs.wl-clipboard}/bin/wl-copy < "$file"
          ;;
        *)
          file="$dir/$(date +%Y-%m-%d-%H%M%S).png"
          ${pkgs.grimblast}/bin/grimblast save "$1" "$file"
          ${pkgs.wl-clipboard}/bin/wl-copy < "$file"
          ;;
      esac
    '')
  ];

  # Replace Hyprland's autogenerated example when returning from another variant.
  xdg.configFile."hypr/hyprland.lua".force = true;

  # GTK 4.24+ 原生接管 ext_background_effect_manager_v1，未声明 backdrop-filter 时
  # 会向合成器提交空模糊区域，导致 Hyprland 跳过全局模糊、只剩窗口半透明。
  # 写入 UWSM Hyprland 专属环境文件，确保 systemd --user、D-Bus 激活与启动器
  # （Noctalia/Strata 等）拉起的 GTK4 应用均继承，且不影响 niri/Umbriel 会话。
  xdg.configFile."uwsm/env-hyprland".text = ''
    export GDK_WAYLAND_DISABLE=ext_background_effect_manager_v1
  '';

  wayland.windowManager.hyprland = {
    enable = true;
    configType = "lua";
    systemd.enable = false;
    portalPackage = null;
    plugins = [
      scrolloverview
      pkgs.hyprlandPlugins.hypr-dynamic-cursors
    ];

    # HM owns the generated Lua file; this module is loaded before settings.
    extraLuaFiles = {
      "scrolling-policy" = {
        content = ./hyprland/scrolling-policy.lua;
        autoLoad = true;
      };
      "token-monitor-size" = {
        content = ./hyprland/token-monitor-size.lua;
        autoLoad = true;
      };
      # Static fallback preserves the former generated palette until Matugen applies.
      "fallback-colors" = {
        content = ''
          hl.config({
            general = {
              ["col.active_border"] = "#4badba",
              ["col.inactive_border"] = "#4badba",
            },
            group = {
              ["col.border_active"] = "#4badba",
              ["col.border_inactive"] = "#4badba",
              ["col.border_locked_active"] = "#4badba",
              ["col.border_locked_inactive"] = "#4badba",
              groupbar = {
                ["col.active"] = "#4badba",
                ["col.inactive"] = "#4badba",
                ["col.locked_active"] = "#4badba",
                ["col.locked_inactive"] = "#4badba",
              },
            },
          })
        '';
        autoLoad = true;
      };
    };

    settings = {
      env = [
        {
          _args = [
            "XCURSOR_SIZE"
            "48"
          ];
        }
        {
          _args = [
            "HYPRCURSOR_SIZE"
            "48"
          ];
        }
        {
          _args = [
            "GDK_WAYLAND_DISABLE"
            "ext_background_effect_manager_v1"
          ];
        }
      ];

      monitor = [
        {
          output = "";
          mode = "preferred";
          position = "auto";
          scale = 1.5;
        }
      ];

      config = {
        plugin = {
          dynamic_cursors = {
            enabled = true;
            mode = "tilt";
            shake = {
              enabled = true;
              effects = false;
            };
          };

          scrolloverview = {
            gesture_distance = 300;
            scale = 0.5;
            workspace_gap = 100;
            layout = "vertical";
            wallpaper = 2;
            blur = true;
            shadow = {
              enabled = true;
              range = 50;
            };
          };
        };

        # debug.disable_logs / debug.disable_time 保持 Hyprland 默认（0.57 均为 true）。
        # 打开后会把 DEBUG 全量写入 $XDG_RUNTIME_DIR/hypr/<instance>/hyprland.log，
        # 也就是 tmpfs 内存：实测约 47-70 MiB/天（活动高峰 100+ MiB/天），
        # 且该目录无轮转、无上限、无清理。
        # 需要取证时临时加回下面三行 → nixos-rebuild switch → hyprctl reload
        # （日志器只在 config.reloaded 事件刷新，hyprctl keyword 不生效），完事删掉。
        #   debug = {
        #     disable_logs = false;
        #     disable_time = false;
        #   };

        general = {
          gaps_in = 5;
          gaps_out = 5;
          border_size = 2;
          resize_on_border = true;
          allow_tearing = false;
          layout = "scrolling";
        };

        decoration = {
          # 与 caelestia 屏幕边框的「内圆角」对齐：边框 rounding=25、thickness=10，
          # 内圆角 = 25 - 10 = 15（见 caelestia Config/borderconfig.hpp 默认值，
          # 本机 shell.json 未覆盖 border 节点，故运行时即此默认值）。
          rounding = 15;
          rounding_power = 2;
          active_opacity = 0.88;
          inactive_opacity = 0.82;
          shadow = {
            enabled = true;
            range = 4;
            render_power = 3;
            color = "rgba(1a1a1aee)";
          };
          blur = {
            enabled = true;
            input_methods = true;
            size = 15;
            passes = 4;
            vibrancy = 0.3;
            ignore_opacity = true;
            popups = true;
            # 忽略 CSD 菜单外圈半透明阴影，避免 Wayland xdg_popup 出现一圈毛玻璃层。
            popups_ignorealpha = 0.6;
          };
        };

        animations = {
          enabled = true;
          workspace_wraparound = true;
        };

        scrolling = {
          column_width = 0.667;
          direction = "right";
          follow_focus = true;
          focus_fit_method = 0;
          # The single-window policy keeps a 75% pseudo window inside this full-width slot.
          fullscreen_on_one_column = true;
          explicit_column_widths = "0.33, 0.5, 0.67, 0.81, 0.96";
        };

        misc = {
          force_default_wallpaper = -1;
          disable_hyprland_logo = false;
        };

        xwayland = {
          force_zero_scaling = true;
        };

        input = {
          kb_layout = "us";
          kb_options = "caps:escape";
          follow_mouse = 0; # 避免鼠标移过窗口时意外切换焦点。
          sensitivity = 0;
          touchpad = {
            natural_scroll = true;
          };
        };

        device = [
          {
            name = "epic-mouse-v1";
            sensitivity = -0.5;
          }
        ];

        binds = {
          drag_threshold = 10;
          workspace_back_and_forth = true;
          allow_workspace_cycles = true;
        };

      };

      window_rule = [
        {
          name = "digup-search-panel";
          # The patched shell gives the compact panel its own title, which is the only
          # stable identity: the Wayland class follows the launcher's argv[0], and
          # DigUp's own XDG autostart entry starts the inner wrapped binary.
          match = {
            title = "^DigUp Search$";
          };
          float = true;
          center = true;
          # Let the client grow the panel with its results and draw its own corners.
          border_size = 0;
          rounding = 0;
          no_shadow = true;
          # CSS draws rounded corners; blurring the rectangular Wayland surface
          # would leave blurred wedges in the transparent pixels outside them.
          no_blur = true;
          opacity = "1 override 1 override";
        }
        {
          name = "kde-polkit-dialog";
          match.class = "^org\\.kde\\.polkit-kde-authentication-agent-1$";
          float = true;
          center = true;
          rounding = 15;
          animation = "popin 87%";
          opacity = "0.96 override 0.96 override";
        }
        {
          name = "token-monitor-tray";
          match.class = "^token-monitor$";
          # Remember floating dimensions without forcing the layout or maximization state.
          persistent_size = true;
        }
        {
          name = "chrome-agent-hidden";
          # 专用 agent Chrome 常驻隐藏工作区 99；silent 表示不跟随切换。
          match.class = "^chrome-agent$";
          workspace = "99 silent";
        }
        {
          name = "clipse-float";
          match = {
            class = "^clipse$";
          };
          float = true;
          center = true;
          size = "60% 70%";
        }
        {
          name = "wechat-popups";
          # 微信菜单、气泡与子弹窗自带透明阴影边距，去掉合成器模糊、阴影、边框与半透明。
          match = {
            class = "^wechat$";
            title = "negative:^(微信|朋友圈|设置|聊天文件|图片和视频|预览)$";
          };
          no_blur = true;
          no_shadow = true;
          border_size = 0;
          rounding = 0;
          opacity = "1 override 1 override";
        }
      ];

      layer_rule = [
        {
          name = "noctalia";
          match = {
            namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd)$";
          };
          no_anim = true;
          ignore_alpha = 0.3;
          blur = true;
          blur_popups = true;
          order = -1;
        }
      ];

      curve = [
        {
          _args = [
            "easeOutQuint"
            {
              type = "bezier";
              points = [
                [
                  0.23
                  1
                ]
                [
                  0.32
                  1
                ]
              ];
            }
          ];
        }
        {
          _args = [
            "linear"
            {
              type = "bezier";
              points = [
                [
                  0
                  0
                ]
                [
                  1
                  1
                ]
              ];
            }
          ];
        }
        {
          _args = [
            "almostLinear"
            {
              type = "bezier";
              points = [
                [
                  0.5
                  0.5
                ]
                [
                  0.75
                  1
                ]
              ];
            }
          ];
        }
        {
          _args = [
            "quick"
            {
              type = "bezier";
              points = [
                [
                  0.15
                  0
                ]
                [
                  0.1
                  1
                ]
              ];
            }
          ];
        }
        {
          _args = [
            "easeInOutCirc"
            {
              type = "bezier";
              points = [
                [
                  0.85
                  0
                ]
                [
                  0.15
                  1
                ]
              ];
            }
          ];
        }
        {
          _args = [
            "easeInCirc"
            {
              type = "bezier";
              points = [
                [
                  0.55
                  0
                ]
                [
                  1
                  0.45
                ]
              ];
            }
          ];
        }
      ];

      animation = [
        {
          leaf = "global";
          enabled = true;
          speed = 10;
          bezier = "linear";
        }
        {
          leaf = "border";
          enabled = true;
          speed = 5.39;
          bezier = "easeOutQuint";
        }
        {
          leaf = "windows";
          enabled = true;
          speed = 4.79;
          bezier = "easeOutQuint";
        }
        {
          leaf = "windowsIn";
          enabled = true;
          speed = 4.1;
          bezier = "easeOutQuint";
          style = "popin 87%";
        }
        {
          leaf = "windowsOut";
          enabled = true;
          speed = 1.49;
          bezier = "linear";
          style = "popin 87%";
        }
        {
          leaf = "fadeIn";
          enabled = true;
          speed = 3.0;
          bezier = "easeInCirc";
        }
        {
          leaf = "fadeOut";
          enabled = true;
          speed = 1.46;
          bezier = "almostLinear";
        }
        {
          leaf = "fade";
          enabled = true;
          speed = 3.03;
          bezier = "quick";
        }
        {
          leaf = "layers";
          enabled = true;
          speed = 3.81;
          bezier = "easeOutQuint";
        }
        {
          leaf = "layersIn";
          enabled = true;
          speed = 4;
          bezier = "easeOutQuint";
          style = "fade";
        }
        {
          leaf = "layersOut";
          enabled = true;
          speed = 1.5;
          bezier = "linear";
          style = "fade";
        }
        {
          leaf = "fadeLayersIn";
          enabled = true;
          speed = 1.79;
          bezier = "almostLinear";
        }
        {
          leaf = "fadeLayersOut";
          enabled = true;
          speed = 1.39;
          bezier = "almostLinear";
        }
        {
          leaf = "workspaces";
          enabled = true;
          speed = 9;
          bezier = "easeInOutCirc";
          style = "slidefadevert";
        }
        {
          leaf = "workspacesIn";
          enabled = true;
          speed = 1.8;
          bezier = "easeInOutCirc";
          style = "slidevert";
        }
        {
          leaf = "workspacesOut";
          enabled = true;
          speed = 1.8;
          bezier = "easeInOutCirc";
          style = "slidevert";
        }
        {
          leaf = "specialWorkspace";
          enabled = true;
          speed = 9;
          bezier = "easeInOutCirc";
          style = "fade";
        }
        {
          leaf = "specialWorkspaceIn";
          enabled = true;
          speed = 3.6;
          bezier = "quick";
          style = "fade";
        }
        {
          leaf = "specialWorkspaceOut";
          enabled = true;
          speed = 1.8;
          bezier = "easeInOutCirc";
          style = "fade";
        }
        {
          leaf = "zoomFactor";
          enabled = true;
          speed = 7;
          bezier = "quick";
        }
      ];
    };

    # Function-valued binds and gesture callbacks remain literal Lua, but are still generated by HM.
    extraConfig = ''

      -- Noctalia 由 systemd user service 拉起（graphical-session.target），此处不再 autostart。

      -- Noctalia theme colors loaded via v5 template system (hyprland-lua user template).

      -- ===== Keybinds =====

      -- ScrollOverview: niri-style workspace overview
      hl.bind("SUPER + G", function()
        hl.plugin.scrolloverview.overview("toggle all")
      end, { description = "工作区总览（ScrollOverview）" })

      -- Caelestia 独有入口 —— 走 desktop-shell-action 分发到 shell IPC。
      -- 注：不用 caelestia 注册的 Hyprland 全局快捷键（hl.dsp.global("caelestia:xxx")），
      -- 实测这条派发在当前 Hyprland 构建下按了没反应；IPC 路径与配置其余部分一致且可用。
      -- 这些动作只在 caelestia 运行时有效（Noctalia 会话下按键无响应，符合预期）；
      -- 两个 shell 都能做的动作同样走分发器，只是分发器里有 noctalia 分支。
      -- 所有 bind 都带 description：Noctalia 的键位速查面板读 hyprctl binds 的
      -- description 字段，缺了就只有键位没有功能说明。
      hl.bind("SUPER + D", hl.dsp.exec_cmd("desktop-shell-action dashboard"), { description = "Dashboard（Caelestia）" })
      hl.bind("SUPER + A", hl.dsp.exec_cmd("desktop-shell-action sidebar"), { description = "侧栏（Caelestia）" })
      hl.bind("SUPER + SHIFT + Q", hl.dsp.exec_cmd("desktop-shell-action session"), { description = "会话菜单（Caelestia）" })
      hl.bind("SUPER + SHIFT + W", hl.dsp.exec_cmd("desktop-shell-action showall"), { description = "总开关：dashboard + OSD" })

      -- Launch
      hl.bind("SUPER + W", hl.dsp.exec_cmd("foot"), { description = "终端 foot" })
      hl.bind("PRINT", hl.dsp.exec_cmd("screenshot screen"), { description = "全屏截图" })
      hl.bind("SHIFT + PRINT", hl.dsp.exec_cmd("screenshot area"), { description = "区域截图（Swappy 编辑）" })
      hl.bind("SUPER + E", hl.dsp.exec_cmd("strata"), { description = "文件管理器 Strata" })
      hl.bind("SUPER + B", hl.dsp.exec_cmd("google-chrome"), { description = "浏览器 Chrome" })
      hl.bind("SUPER + C", hl.dsp.exec_cmd("desktop-shell-action clipboard"), { description = "剪贴板历史" })
      hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("desktop-shell-action clipboard-delete"), { description = "删除剪贴板条目" })
      hl.bind("SUPER + SHIFT + escape", hl.dsp.exec_cmd("desktop-shell-action lock"), { description = "锁屏" })
      hl.bind("SUPER + SHIFT + PRINT", hl.dsp.exec_cmd("desktop-shell-action screenshot"), { description = "区域截图并复制" })
      hl.bind("SUPER + N", hl.dsp.exec_cmd("foot -e nvim"), { description = "Neovim（foot）" })
      hl.bind("SUPER + O", hl.dsp.exec_cmd("obsidian"), { description = "Obsidian" })
      hl.bind("SUPER + SHIFT + SPACE", hl.dsp.exec_cmd("digup-shell --toggle"), { description = "DigUp 内容搜索" })
      hl.bind("SUPER + SPACE", hl.dsp.exec_cmd("desktop-shell-action launcher"), { description = "应用启动器" })
      hl.bind("SUPER + SHIFT + P", hl.dsp.exec_cmd("desktop-shell-action control"), { description = "控制中心" })
      hl.bind("SUPER + comma", hl.dsp.exec_cmd("desktop-shell-action settings"), { description = "设置面板" })
      hl.bind("SUPER + SHIFT + slash", hl.dsp.exec_cmd("noctalia msg panel-toggle kenn/keybind-cheatsheet:cheatsheet"), { description = "快捷键速查表" })
      hl.bind("SUPER + SHIFT + D", hl.dsp.exec_cmd("darkman toggle"), { description = "深浅模式切换（Darkman）" })
      -- ScrollOverview: compositor-level overview, independent of desktop shell.
      hl.bind("SUPER + TAB", function()
        hl.plugin.scrolloverview.overview("toggle all")
      end, { description = "工作区总览（ScrollOverview）" })

      -- Window management
      hl.bind("SUPER + Q", hl.dsp.window.close(), { description = "关闭窗口" })
      hl.bind("SUPER + V", hl.dsp.window.float({ action = "toggle" }), { description = "浮动/平铺切换" })
      hl.bind("SUPER + F", hl.dsp.window.fullscreen({ action = "toggle" }), { description = "全屏切换" })
      hl.bind("SUPER + P", hl.dsp.window.pseudo(), { description = "伪平铺切换" })
      hl.bind("SUPER + SHIFT + M", hl.dsp.exit(), { description = "退出 Hyprland 会话" })

      -- Focus
      hl.bind("SUPER + H", hl.dsp.focus({ direction = "l" }), { description = "焦点向左" })
      hl.bind("SUPER + J", hl.dsp.focus({ direction = "d" }), { description = "焦点向下" })
      hl.bind("SUPER + K", hl.dsp.focus({ direction = "u" }), { description = "焦点向上" })
      hl.bind("SUPER + L", hl.dsp.focus({ direction = "r" }), { description = "焦点向右" })
      hl.bind("SUPER + left", hl.dsp.focus({ direction = "l" }), { description = "焦点向左" })
      hl.bind("SUPER + right", hl.dsp.focus({ direction = "r" }), { description = "焦点向右" })
      hl.bind("SUPER + up", hl.dsp.focus({ direction = "u" }), { description = "焦点向上" })
      hl.bind("SUPER + down", hl.dsp.focus({ direction = "d" }), { description = "焦点向下" })

      -- Workspace
      -- 键盘切工作区：[ 上一个 / ] 下一个，与 Super+滚轮方向一致。
      hl.bind("SUPER + bracketleft", hl.dsp.focus({ workspace = "e-1" }), { description = "上一个工作区" })
      hl.bind("SUPER + bracketright", hl.dsp.focus({ workspace = "e+1" }), { description = "下一个工作区" })
      hl.bind("SUPER + 1", hl.dsp.focus({ workspace = 1 }), { description = "切到工作区 1" })
      hl.bind("SUPER + 2", hl.dsp.focus({ workspace = 2 }), { description = "切到工作区 2" })
      hl.bind("SUPER + 3", hl.dsp.focus({ workspace = 3 }), { description = "切到工作区 3" })
      hl.bind("SUPER + 4", hl.dsp.focus({ workspace = 4 }), { description = "切到工作区 4" })
      hl.bind("SUPER + 5", hl.dsp.focus({ workspace = 5 }), { description = "切到工作区 5" })
      hl.bind("SUPER + 6", hl.dsp.focus({ workspace = 6 }), { description = "切到工作区 6" })
      hl.bind("SUPER + 7", hl.dsp.focus({ workspace = 7 }), { description = "切到工作区 7" })
      hl.bind("SUPER + 8", hl.dsp.focus({ workspace = 8 }), { description = "切到工作区 8" })
      hl.bind("SUPER + 9", hl.dsp.focus({ workspace = 9 }), { description = "切到工作区 9" })
      hl.bind("SUPER + 0", hl.dsp.focus({ workspace = 10 }), { description = "切到工作区 10" })

      -- Move to workspace
      hl.bind("SUPER + SHIFT + 1", hl.dsp.window.move({ workspace = "1" }), { description = "窗口移到工作区 1" })
      hl.bind("SUPER + SHIFT + 2", hl.dsp.window.move({ workspace = "2" }), { description = "窗口移到工作区 2" })
      hl.bind("SUPER + SHIFT + 3", hl.dsp.window.move({ workspace = "3" }), { description = "窗口移到工作区 3" })
      hl.bind("SUPER + SHIFT + 4", hl.dsp.window.move({ workspace = "4" }), { description = "窗口移到工作区 4" })
      hl.bind("SUPER + SHIFT + 5", hl.dsp.window.move({ workspace = "5" }), { description = "窗口移到工作区 5" })
      hl.bind("SUPER + SHIFT + 6", hl.dsp.window.move({ workspace = "6" }), { description = "窗口移到工作区 6" })
      hl.bind("SUPER + SHIFT + 7", hl.dsp.window.move({ workspace = "7" }), { description = "窗口移到工作区 7" })
      hl.bind("SUPER + SHIFT + 8", hl.dsp.window.move({ workspace = "8" }), { description = "窗口移到工作区 8" })
      hl.bind("SUPER + SHIFT + 9", hl.dsp.window.move({ workspace = "9" }), { description = "窗口移到工作区 9" })
      hl.bind("SUPER + SHIFT + 0", hl.dsp.window.move({ workspace = "10" }), { description = "窗口移到工作区 10" })

      -- Special workspace
      hl.bind("SUPER + S", hl.dsp.workspace.toggle_special("magic"), { description = "特殊工作区 magic 切换" })
      hl.bind("SUPER + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }), { description = "移入特殊工作区 magic" })

      -- Window resize actions
      hl.bind("SUPER + CTRL + left", hl.dsp.window.resize({ x = -50, y = 0, relative = true }), { description = "窗口向左缩放 50px" })
      hl.bind("SUPER + CTRL + right", hl.dsp.window.resize({ x = 50, y = 0, relative = true }), { description = "窗口向右缩放 50px" })
      hl.bind("SUPER + CTRL + up", hl.dsp.window.resize({ x = 0, y = -50, relative = true }), { description = "窗口向上缩放 50px" })
      hl.bind("SUPER + CTRL + down", hl.dsp.window.resize({ x = 0, y = 50, relative = true }), { description = "窗口向下缩放 50px" })
      hl.bind("SUPER + CTRL + H", hl.dsp.window.resize({ x = -50, y = 0, relative = true }), { description = "窗口向左缩放 50px" })
      hl.bind("SUPER + CTRL + L", hl.dsp.window.resize({ x = 50, y = 0, relative = true }), { description = "窗口向右缩放 50px" })
      hl.bind("SUPER + CTRL + K", hl.dsp.window.resize({ x = 0, y = -50, relative = true }), { description = "窗口向上缩放 50px" })
      hl.bind("SUPER + CTRL + J", hl.dsp.window.resize({ x = 0, y = 50, relative = true }), { description = "窗口向下缩放 50px" })

      -- Window resize presets for a 2880x1800 @ 1.5x display.
      -- Hyprland uses logical pixels here, so the effective size is 1920x1200.
      -- relative=false means absolute pixel size (maps to resizewindow x y exact).
      hl.bind("SUPER + CTRL + 1", hl.dsp.window.resize({ x = 192, y = 1200, relative = false }), { description = "窗口宽度 192px（预设）" })
      hl.bind("SUPER + CTRL + 2", hl.dsp.window.resize({ x = 384, y = 1200, relative = false }), { description = "窗口宽度 384px（预设）" })
      hl.bind("SUPER + CTRL + 3", hl.dsp.window.resize({ x = 576, y = 1200, relative = false }), { description = "窗口宽度 576px（预设）" })
      hl.bind("SUPER + CTRL + 4", hl.dsp.window.resize({ x = 768, y = 1200, relative = false }), { description = "窗口宽度 768px（预设）" })
      hl.bind("SUPER + CTRL + 5", hl.dsp.window.resize({ x = 960, y = 1200, relative = false }), { description = "窗口宽度 960px（预设）" })
      hl.bind("SUPER + CTRL + 6", hl.dsp.window.resize({ x = 1152, y = 1200, relative = false }), { description = "窗口宽度 1152px（预设）" })
      hl.bind("SUPER + CTRL + 7", hl.dsp.window.resize({ x = 1344, y = 1200, relative = false }), { description = "窗口宽度 1344px（预设）" })
      hl.bind("SUPER + CTRL + 8", hl.dsp.window.resize({ x = 1536, y = 1200, relative = false }), { description = "窗口宽度 1536px（预设）" })
      hl.bind("SUPER + CTRL + 9", hl.dsp.window.resize({ x = 1728, y = 1200, relative = false }), { description = "窗口宽度 1728px（预设）" })
      hl.bind("SUPER + CTRL + 0", hl.dsp.window.resize({ x = 1920, y = 1200, relative = false }), { description = "窗口宽度 1920px（预设）" })

      -- Window move（方向键与 Vim 键一一对应：h 左 / j 下 / k 上 / l 右）
      hl.bind("SUPER + SHIFT + left", hl.dsp.window.move({ direction = "l" }), { description = "窗口左移" })
      hl.bind("SUPER + SHIFT + right", hl.dsp.window.move({ direction = "r" }), { description = "窗口右移" })
      hl.bind("SUPER + SHIFT + up", hl.dsp.window.move({ direction = "u" }), { description = "窗口上移" })
      hl.bind("SUPER + SHIFT + down", hl.dsp.window.move({ direction = "d" }), { description = "窗口下移" })
      hl.bind("SUPER + SHIFT + H", hl.dsp.window.move({ direction = "l" }), { description = "窗口左移" })
      hl.bind("SUPER + SHIFT + J", hl.dsp.window.move({ direction = "d" }), { description = "窗口下移" })
      hl.bind("SUPER + SHIFT + K", hl.dsp.window.move({ direction = "u" }), { description = "窗口上移" })
      hl.bind("SUPER + SHIFT + L", hl.dsp.window.move({ direction = "r" }), { description = "窗口右移" })

      -- Window swap
      hl.bind("SUPER + ALT + left", hl.dsp.window.swap({ direction = "l" }), { description = "与左窗交换" })
      hl.bind("SUPER + ALT + right", hl.dsp.window.swap({ direction = "r" }), { description = "与右窗交换" })
      hl.bind("SUPER + ALT + up", hl.dsp.window.swap({ direction = "u" }), { description = "与上窗交换" })
      hl.bind("SUPER + ALT + down", hl.dsp.window.swap({ direction = "d" }), { description = "与下窗交换" })
      hl.bind("SUPER + ALT + H", hl.dsp.window.swap({ direction = "l" }), { description = "与左窗交换" })
      hl.bind("SUPER + ALT + J", hl.dsp.window.swap({ direction = "d" }), { description = "与下窗交换" })
      hl.bind("SUPER + ALT + K", hl.dsp.window.swap({ direction = "u" }), { description = "与上窗交换" })
      hl.bind("SUPER + ALT + L", hl.dsp.window.swap({ direction = "r" }), { description = "与右窗交换" })

      -- Mouse workspace scroll
      hl.bind("SUPER + mouse_down", function()
        hl.dispatch(hl.dsp.focus({ workspace = "e+1" }))
      end, { description = "工作区向下翻" })
      hl.bind("SUPER + mouse_up", function()
        hl.dispatch(hl.dsp.focus({ workspace = "e-1" }))
      end, { description = "工作区向上翻" })

      -- Mouse window drag/resize
      hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "拖动窗口（左键）" })
      hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "缩放窗口（右键）" })

      -- Media / brightness (long-press for repeating)
      hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 2%+"), { repeating = true, description = "音量 +2%" })
      hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 2%-"), { repeating = true, description = "音量 -2%" })
      hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { description = "静音切换" })
      hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { description = "麦克风静音切换" })
      -- 媒体播放键：两个 shell 都有实现，走分发器
      hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("desktop-shell-action media-playpause"), { description = "播放/暂停" })
      hl.bind("XF86AudioPause", hl.dsp.exec_cmd("desktop-shell-action media-playpause"), { description = "播放/暂停" })
      hl.bind("XF86AudioNext", hl.dsp.exec_cmd("desktop-shell-action media-next"), { description = "下一首" })
      hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("desktop-shell-action media-prev"), { description = "上一首" })
      hl.bind("XF86AudioStop", hl.dsp.exec_cmd("desktop-shell-action media-stop"), { description = "停止播放" })
      hl.bind("XF86TouchpadToggle", hl.dsp.exec_cmd("toggle-touchpad"), { description = "触摸板开关" })
      hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("desktop-shell-action brightness-up"), { repeating = true, description = "亮度 +5%" })
      hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("desktop-shell-action brightness-down"), { repeating = true, description = "亮度 -5%" })

      -- ===== Dynamic Cursors per-shape rules =====
      -- 全局默认 mode = "tilt"（日常指针/链接跟随倾斜）；
      -- 拖拽/抓取走 stretch 弹性反馈；文本选择、准星与边框缩放保持 none 以便精准对准。
      if hl.plugin.dynamic_cursors then
        for _, shape in ipairs({
          "grab",
          "grabbing",
          "move",
          "all-scroll",
          "dnd-ask",
        }) do
          hl.plugin.dynamic_cursors.shape_rule({ shape = shape, mode = "stretch" })
        end

        for _, shape in ipairs({
          "text",
          "vertical-text",
          "crosshair",
          "cell",
          "e-resize",
          "n-resize",
          "ne-resize",
          "nw-resize",
          "s-resize",
          "se-resize",
          "sw-resize",
          "w-resize",
          "ew-resize",
          "ns-resize",
          "nesw-resize",
          "nwse-resize",
          "col-resize",
          "row-resize",
          "all-resize",
        }) do
          hl.plugin.dynamic_cursors.shape_rule({ shape = shape, mode = "none" })
        end
      end

      -- ===== Gestures =====

      -- 4-finger vertical: ScrollOverview overview swipe (up/down)
      hl.plugin.scrolloverview.gesture({ fingers = 4, direction = "vertical" })

      -- 3-finger vertical: workspace switch
      hl.gesture({ fingers = 3, direction = "vertical", action = "workspace" })

      -- 3-finger horizontal: smooth scroll_move (Task #6)
      hl.gesture({ fingers = 3, direction = "left", action = "scroll_move" })
      hl.gesture({ fingers = 3, direction = "right", action = "scroll_move" })
    '';
  };

  # fcitx5 XDG autostart: 崩溃后自动拉起
  xdg.configFile."systemd/user/app-org.fcitx.Fcitx5@autostart.service.d/restart.conf".text = ''
    [Service]
    Restart=on-failure
    RestartSec=3
  '';

  # 补全（跟随消费者）：hyprctl（动态生成）+ hyprland + hyprpm。
  xdg.configFile."fish/completions/hyprctl.fish".source = hyprctlFishCompletion;

  xdg.configFile."fish/completions/hyprland.fish".text = ''
    complete -c hyprland -s h -l help -d "Show help message"
    complete -c hyprland -s v -l version -d "Print version"
    complete -c hyprland -l version-json -d "Print version as JSON"
    complete -c hyprland -s c -l config -r -d "Specify config file to use"
    complete -c hyprland -l socket -x -d "Set Wayland socket name"
    complete -c hyprland -l wayland-fd -x -d "Set Wayland socket fd"
    complete -c hyprland -l safe-mode -d "Start in safe mode"
    complete -c hyprland -l systeminfo -d "Print system info"
    complete -c hyprland -l verify-config -d "Verify config and exit"
  '';
}
