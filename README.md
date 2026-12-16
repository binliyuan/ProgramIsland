# 编程岛 / Program Island

用 Godot 4.7 开发的本地编程闯关项目。打开 `project.godot`，运行主场景 `Main.tscn`，从首页进入浮岛航线。新存档默认使用 Python。点击岛屿可浏览小节和关卡缩略图，绿色表示起点，金色表示信标，紫色表示晶体。每章可单独开始，章内顺序解锁。

## 课程

Python 共 14 章、920 关，满分 3000 能量。章节主题与各节数量按 2026 年 12 月 16 日右侧 Python 课程目录核对。保留本地原有的两章 80 关和项目素材，新增 840 关使用本地创作的任务、教学程序、规则与地图。课程分布可对照，题面与关卡设计独立。离线存档不与网站账号同步。

| 章节 | 主题 | 各小节关数 | 合计 |
| --- | --- | --- | ---: |
| 南极科考 | 运动与转向 | 5 / 5 / 10 / 20 | 40 |
| 南极危机 | 循环、环线、折线和 U 型路径 | 10 / 10 / 20 / 20 | 60 |
| 雨林守护 | 变量与运算 | 40 / 20 / 20 / 20 | 100 |
| 火山探秘 | 分支结构 | 20 / 20 / 20 / 20 / 10 | 90 |
| 草原重生 | 嵌套循环、载具和分支 | 20 / 20 / 10 / 20 | 70 |
| 海洋守卫 | 等差、等比数列 | 20 / 20 / 20 / 20 | 80 |
| 城市绿洲 | 函数、循环和分支 | 20 / 20 / 20 / 20 / 20 | 100 |
| 能源新纪元 | 列表与递推 | 10 / 20 / 20 / 10 / 20 | 80 |
| 未来保卫战 | 函数参数 | 20 / 10 / 10 / 20 / 20 | 80 |
| 时空修复 | 递归及优化 | 20 / 20 / 20 / 10 / 10 | 80 |
| 星际征途 | 侦测、广度与深度优先搜索 | 20 / 20 / 10 / 10 / 20 | 80 |
| AI 南极科考 | 框选和分类 | 4 / 6 / 5 / 5 | 20 |
| AI 南极危机 | 学习率和批次大小 | 5 / 5 / 5 / 5 | 20 |
| AI 雨林守护 | 道路识别和综合调优 | 5 / 5 / 5 / 5 | 20 |

- Python 使用内置教学解释器，支持整数、条件、循环、函数、列表、递归和棋盘指令。单次运行限制为 512 行、5 万次求值预算和 512 个回放动作。代码在游戏内解释执行，无法导入外部 Python 库。
- 图形化与 C++ 课程子集共用 860 个常规棋盘，支持基本动作、控制结构和科考装备。进阶题的填空、参考程序和代码行数目标以 Python 为准。AI 课程按钮会切到 Python。独立练习不计入章节总数。
- 按任务说明收集晶体、喂食、拍摄、换乘或通过路标，抵达信标后结算。跳跃只用于裂缝。步行、跳跃和转向计步，乘车位移不计步。拖动可旋转场景，滚轮可缩放。重置可中断播放。
- 常规关完成得 1 点，代码行数与步数达标各加 1 点。AI 关按模拟准确率乘以 5 计基础分，另外两项各 1 点。每种模式分别保存每关历史最高能量。
- AI 实验室用本地绘制的样本模拟数据标注、调参和验证，评分来自框选重合度、类别和参数匹配。达到 60% 后点击应用模型，在终点调用本关模型。此过程不上传图片，不运行外部机器学习服务。
- 进度保存在 `user://progress.cfg`。原有第 1 章和第 2 章的关卡 ID 继续有效。第二章按主题重排，已通关的旧题可重玩，继续学习会补齐未完成的新题。编辑区草稿在本次运行期间按模式与关卡暂存。

## 运行与验证

以下命令在项目根目录运行。macOS 上可用 `/Applications/Godot.app/Contents/MacOS/Godot` 替换 `godot`。首次检出先导入资源。

```bash
godot --headless --path . --import
godot --path .
```

测试使用独立临时存档。全量场景测试需要等待最后一行显示 920 关和 3000 能量。

```bash
godot --headless --path . -s tools/test_program.gd
godot --headless --path . -s tools/verify_campaign.gd
godot --headless --path . -s tools/verify_ai_lab.gd
godot --headless --path . --fixed-fps 60 -s tools/smoke_ai_lab.gd
godot --headless --path . --fixed-fps 60 -s tools/smoke_navigation.gd
godot --headless --path . --fixed-fps 60 -s tools/smoke_campaign.gd -- --all
```

- `verify_campaign.gd` 检查 920 个编号、分节、题目字段、地图和参考解是否一致，重放常规关 C++ 基础指令，检查误判通关与未达标模型。
- `smoke_campaign.gd` 实例化主场景、代码编辑器、3D 棋盘、AI 面板和结算界面。省略 `-- --all` 时仅运行每章首尾两关。换成 `-- --level 3 40` 可单独回放第 3 章第 40 关。无头回放检查逻辑与动画位置，不做逐帧像素比较。
- `smoke_navigation.gd` 测试点选、跳转、失败重试、成绩隔离和存档迁移。AI 界面鼠标测试在 `smoke_ai_lab.gd` 中。
- Web 和 Android 使用现有导出预设。导出 Web 后需通过 HTTP 服务打开。仓库中历史 APK 需要重新导出才能包含本版本。

## 开发入口

`scripts/ice_chapter.gd` 统一管理关号和章节。`antarctic_chapter.gd`、`antarctic_crisis.gd` 定义前两章。`course_content.gd` 和 `content/` 定义其余常规关的程序模板、路线与迷宫。`ai_content.gd`、`ai_lab.gd` 与 `ai/` 负责 AI 教学。修改关卡时同时检查题干、起始代码、参考程序、目标步数和课程计数。

`lesson_parser.gd` 和 `lesson_runtime.gd` 解析并执行教学语言，`program.gd` 生成棋盘动作，`board.gd` 播放动作，`campaign_rules.gd` 负责判定和计分。`main.gd` 负责导航、编辑和进度。

字体 `assets/fonts/NotoSansSC.ttf` 使用 SIL Open Font License，许可证见同目录 `OFL-NotoSansSC.txt`。
