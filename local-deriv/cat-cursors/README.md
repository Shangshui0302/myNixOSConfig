# cat-cursors 资产来源记录

「普通的鼠标指针」V1.5（修复版）官方 Linux 安装包，随包入库供
`local-deriv/cat-cursors.nix` 构建使用。

- 文件：`cat-cursors-v1.5-fix_linux.zip`（上游原文件名：
  `普通的鼠标指针V1.5（修复版）_linux.zip`）
- sha256：`5e93e1aec17f97e4c23f7efec1feb16f06429e1e946d44375a3bb16563828010`
- 作者：B 站 up「HappyCadogt」（uid 406949928）
- 获取方式：up 主 bilibili 最新相关动态附件（无固定 URL，故随包入库）
- 上游同步发布的第三方移植（已失效，仅作参考）：
  https://blog.ryanyuan.top/2026/02/10/cat-cursors/
  （GitHub 源仓库 `Tseshongfeeshur/cat-cursors` 已删除，AUR `cat-cursors-git` 因此不可构建）
- 许可：上游 readme（公主の话.txt）声明「本鼠标指针用于与小伙伴们免费学习交流，
  传播请声明作者～」，未给出 SPDX标识；本包仅作个人配置使用。

## 内容

zip 内为 Simple Cursor Maker（简易指针制作器）导出的标准 XCursor 主题
`scm-regular-mouse-pointer-2d1c4525/`（`index.theme` + `cursors/` 共 43 个指针文件）
及上游 `install.sh`（面向 KDE/GNOME/XFCE 等，Hyprland 上不生效，本仓库不使用）。

主题规格：6 档尺寸 24/32/48/64/96/128；正常指针 206 帧、链接手型 94 帧、
忙碌 44~45 帧、文本 140 帧、纵向缩放 164 帧、横向缩放 127 帧（均 33ms/帧），
其余为静态指针；未压缩总体积约 369MB。

## 构建时裁剪

`slim_xcursor.py` 只保留 `sizes` 参数指定的尺寸档（默认为全部六档原生尺寸
24/32/48/64/96/128，约 369MB；可传子集裁剪，如 [24 32 48] 约 43MB），
逐字节保留像素、热点与帧延迟，并在写出后重新解析校验。
独立交叉验证：用 xcur2png 分别导出原文件与裁剪文件，保留档的 618 帧
PNG 逐像素一致，size/xhot/yhot/delay 元数据零差异。
