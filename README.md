# MPV Danmaku Toolkit

在 Windows 上为 MPV 安装弹幕搜索、渲染和本地弹幕 API 的一键工具包。

它解决公共弹弹Play API 配额耗尽后搜索有结果、进入剧集却显示“无结果”的问题，并采用经过实际验证的动画弹幕源优先级。

## 特点

- Bilibili 弹幕优先
- 腾讯视频、爱奇艺、优酷作为后续来源
- Animeko 与弹弹Play作为兜底
- 本地 API 只监听 `127.0.0.1`
- 自动生成随机访问令牌
- 使用 npmmirror 下载 Node.js 和 npm 依赖
- 使用独立的 `danmu-api-node.exe` 进程名，避免被其他 Node 服务误杀
- 后台守护脚本每 15 秒检查一次，意外退出后自动恢复
- 可安装到标准 MPV 配置目录或便携版 `portable_config`
- 自动备份已有的 `uosc_danmaku` 插件和配置
- 可选开机静默启动

来源顺序：

```text
Bilibili → Tencent Video → iQIYI → Youku → Animeko → DandanPlay
```

不会强制合并不同平台的剧集编号，避免错集后弹幕数量骤减。

## 要求

- Windows 10/11
- PowerShell 5.1 或更高版本
- MPV
- 安装时能够访问 GitHub 与 npmmirror

不需要预先安装 Node.js。

## 安装

先下载或克隆本仓库，然后打开 PowerShell。

标准 MPV：

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

指定便携版 MPV 的配置目录：

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 `
  -MpvConfigDir "D:\path\to\mpv\portable_config"
```

不添加开机启动：

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -NoAutostart
```

安装完成后重启 MPV，通过 `uosc_danmaku` 菜单搜索动画名称并选择对应剧集。

搜索标题应尽量使用正式译名。例如《吹响吧！上低音号》可以正确匹配 Bilibili 第一季，实测第一话约 5,200 条弹幕。

## 卸载

标准 MPV：

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
```

便携版 MPV：

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1 `
  -MpvConfigDir "D:\path\to\mpv\portable_config"
```

添加 `-KeepRuntime` 可以保留已经下载的本地 API 和 Node.js。

## 文件位置

默认运行目录：

```text
%LOCALAPPDATA%\mpv-danmaku-toolkit
```

默认 MPV 配置目录：

```text
%APPDATA%\mpv
```

弹幕 API 默认地址由安装程序自动写入 MPV 配置：

```text
http://127.0.0.1:9321/<随机令牌>
```

## 上游项目

- [Tony15246/uosc_danmaku](https://github.com/Tony15246/uosc_danmaku) — MPV 弹幕插件，MIT License
- [huangxd-/danmu_api](https://github.com/huangxd-/danmu_api) — 本地弹幕聚合 API，AGPL-3.0 License

本仓库保留了随插件分发的原始 MIT 许可证。`danmu_api` 不包含在仓库中，安装脚本会从其官方仓库下载固定提交版本。

## 说明

弹幕内容来自第三方平台。本项目不提供或托管弹幕数据，各平台接口随时可能变化。请遵守所在地法律以及相关平台的服务条款。
