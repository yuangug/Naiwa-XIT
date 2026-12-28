# 奶蛙游厦工 3.7.1

厦门工学院校园的个人非商业漫游游戏，使用 Godot 4.8 制作。3.7.1 调整了树干、灌木、树冠落地和石材的碰撞音效。

## Windows 版

前往 [v3.7.1 Release](https://github.com/yuangug/Naiwa-XIT/releases/tag/v3.7.1) 下载 Windows x64 版 EXE 和说明包。双击 EXE 即可启动。模型、贴图和音效已内嵌。说明包包含完整署名和 OSM 数据。

按 Tab 切换漫游和沙盒，按 2 切到跑车，按 3 切到推土机，按 R 复原沙盒。[完整玩法说明](docs/玩法说明.txt)

## Godot 源码

[Godot 工程入口](game/project.godot) 位于 game 目录。这里包含 3.7.1 的游戏脚本、场景、着色器、配置、结构化数据和调试工具。直接克隆后可查看源码。要在 Godot 编辑器中运行或重新导出，需要先补齐本地开发资产。

将原 3.7.1 开发工程 editions/Game371/game 中的 campus、art、actors、sound 和 vehicles 目录合并到克隆的 game 目录，保留原始资源的目录结构及导入设置。使用 Godot 4.8 打开工程，安装对应的 Windows 导出模板。在仓库根目录创建 build 目录，然后使用 Windows Desktop 预设导出。

## 署名

奶蛙模型由 sheepbooy 制作，按 CC BY-NC 4.0 使用。学校名称和标识用于校园场景复原。本项目为个人非商业作品。[资产与许可说明](game/credits/about.txt) · [OpenStreetMap 数据说明](docs/Roads.txt)
