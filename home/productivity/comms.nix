{ lib, pkgs, ... }:

let
  audioCastBin = pkgs.writeShellApplication {
    name = "audio-cast";
    runtimeInputs = with pkgs; [
      coreutils
      gawk
      glibc.bin
      pipewire
    ];
    text = ''
      host="''${AUDIO_CAST_HOST:-MyLabWin.lan}"
      port="''${AUDIO_CAST_PORT:-46000}"
      runtime_dir="''${XDG_RUNTIME_DIR:-/tmp}"
      conf_file="$runtime_dir/audio-cast.conf"

      resolve_ip() {
        getent ahostsv4 "$host" 2>/dev/null \
          | awk '$2 == "STREAM" && $1 !~ /^198\.18\./ { print $1; exit }'
      }

      ip=""
      for _ in $(seq 1 15); do
        ip="$(resolve_ip || true)"
        if [ -n "$ip" ]; then
          break
        fi
        sleep 1
      done

      if [ -z "$ip" ]; then
        echo "audio-cast: target $host not reachable on current LAN; skipping"
        exit 0
      fi

      cat > "$conf_file" <<EOF
      context.properties = {
          log.level = 1
      }
      context.spa-libs = {
          audio.convert.* = audioconvert/libspa-audioconvert
          support.*       = support/libspa-support
      }
      context.modules = [
          { name = libpipewire-module-rt
              args = { nice.level = -11 }
              flags = [ ifexists nofail ]
          }
          { name = libpipewire-module-protocol-native }
          { name = libpipewire-module-client-node }
          { name = libpipewire-module-adapter }
          { name = libpipewire-module-rtp-sink
              args = {
                  destination.ip   = "$ip"
                  destination.port = $port
                  net.mtu          = 1400
                  net.ttl          = 1
                  net.loop         = false
                  sess.min-ptime   = 4
                  sess.max-ptime   = 4
                  sess.name        = "Audio Cast ($host)"
                  sess.media       = "audio"
                  audio.format     = "S24BE"
                  audio.rate       = 48000
                  audio.channels   = 2
                  audio.position   = [ FL FR ]
                  stream.props = {
                      node.name        = "audio-cast-sink"
                      node.description = "Audio Cast (MyLabWin)"
                      media.class      = "Audio/Sink"
                      priority.session = 1500
                  }
              }
          }
      ]
      EOF

      echo "audio-cast: casting PipeWire RTP (24-bit 48kHz S24BE lossless) to $host ($ip:$port)"
      exec pipewire -c "$conf_file"
    '';
  };
  # 微信 4.1.13+ 原生支持 Wayland；宿主机全局导出了 QT_IM_MODULE=fcitx 与
  # Qt5/6 插件主题变量，会阻止上游 wrapper 在 Wayland 下启用 text-input-unstable-v3，
  # 并可能把 ABI 不兼容的外部 Qt 插件注入微信静态链接的 Qt6。
  # 仅做薄封装清理上述变量，Wayland/X11 自动检测与桌面文件沿用 pkgs.wechat。
  wechatWrapped = pkgs.symlinkJoin {
    name = "wechat-${pkgs.wechat.version}";
    paths = [ pkgs.wechat ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      rm "$out/bin/wechat"
      makeWrapper "${pkgs.wechat}/bin/wechat" "$out/bin/wechat" \
        --unset QT_IM_MODULE \
        --unset QT_PLUGIN_PATH \
        --unset QT_QPA_PLATFORMTHEME \
        --unset QT_STYLE_OVERRIDE
    '';
  };
in
{
  home.packages = with pkgs; [
    qq
    wechatWrapped
    lan-mouse
  ];

  # 让 lan-mouse daemon 随图形会话独立常驻后台；
  # 之后按需打开/关闭 GUI 窗口仅附着或断开前端，不会中断键鼠共享。
  # 显式使用 layer-shell 捕获后端，绕开 xdg-desktop-portal-hyprland 1.5.0
  # InputCapture 的坐标越界弹跳与 EIS socket 泄漏问题（Hyprland / niri 均支持）。
  systemd.user.services.lan-mouse = {
    Unit = {
      Description = "Lan Mouse Software KVM Daemon";
      After = [ "graphical-session.target" ];
      Requisite = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.lan-mouse}/bin/lan-mouse --capture-backend layer-shell daemon";
      Restart = "on-failure";
      RestartSec = 3;
      TimeoutStopSec = 5;
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  # 音频广播服务：通过 PipeWire 原生 RTP 单播将本机声音实时发送到局域网 Windows 接收端。
  # 支持标准 systemctl --user enable/disable/start/stop audio-cast.service；
  # 离开实验室网络解析不到 MyLabWin.lan 时正常退出，不报错刷屏。
  systemd.user.services.audio-cast = {
    Unit = {
      Description = "Audio Cast to MyLabWin (PipeWire RTP)";
      After = [
        "graphical-session.target"
        "pipewire.service"
        "wireplumber.service"
      ];
      Wants = [
        "pipewire.service"
        "wireplumber.service"
      ];
      Requisite = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${lib.getExe audioCastBin}";
      Restart = "on-failure";
      RestartSec = 5;
      TimeoutStopSec = 5;
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };
}
