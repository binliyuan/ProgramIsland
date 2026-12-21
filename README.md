# 小芽编程岛 / Program Island

用 Godot 4.7 开发的本地编程闯关项目。打开 `project.godot`，运行主场景 `Main.tscn`。首页提供简体中文、繁體中文和 English 三种显示语言。课程内容使用简体中文。

- 第一次玩可点「创建档案」，取一个昵称，设置四位数字口令。下次输入昵称和口令即可继续。在地图右上角点「退出登录」可切换档案。口令仅用于区分本机档案，存档未加密，请勿使用真实姓名或重要密码。
- 「游客进入」沿用原来的 `user://progress.cfg`。工程内部名称保留为「编程岛」，以便找到原有进度。每个新档案单独保存课程、通关记录、能量和模型成绩。Web 版的进度保存在当前浏览器，清除站点数据会删除本机档案。
- 首页下方的关卡介绍每 6.5 秒换一章。可暂停、点箭头或菱形切换。点图查看任务，点「选择本章」，登录或游客进入后直达该章。未选章节时进入浮岛航线。
- 点击顶栏的音符可关闭或恢复背景音乐。音乐偏好保存在本机的 `user://progress.cfg.audio.cfg`，游客与本机档案共用，不改变通关记录。
- 没有旧存档或档案时，种子精灵会从首页开始带路。老玩家可在首页、浮岛航线、选关或训练区点「新手引导」。点「重听」可再听当前这句，点「语音开」可只看字幕。跳过引导或在引导中通关后，后续页面不再自动讲解。引导和语音偏好保存在本机的 `user://progress.cfg.guide.cfg`，各档案共用。

首关「下船」会根据当前课程引导玩家添加积木、插入 Python 指令或填写 C++ 步数。金色边框标出当前操作，编辑时会按实际内容更新。点「下一步」或左箭头也能手动浏览。其他关卡可查看任务、编辑、训练模型和运行程序的通用说明。

[20 段普通话旁白](assets/voice/guide) 由微软 Edge 在线语音晓伊（`zh-CN-XiaoyiNeural`，语速 +5%，音调 +24 Hz）根据[固定台词](scripts/guide_lines.gd)预先合成。游戏直接播放随包 MP3，无需联网、语音模型或 API 密钥。首页字幕跟随显示语言，配音始终使用普通话。

新存档默认使用 Python。每章可单独开始，章内按顺序解锁。

要直接检查任意一关，在地图底部点击「全关演示」，选择课程、章节和小节后进入关卡。演示载入当前语言的完整程序，点击「运行程序」可以暂停、单步或继续回放。AI 演示使用本地标准样本计算模拟成绩。演示不会修改个人通关记录、模型和草稿。点击「退出演示」可返回正常练习。

## 天树之旅

小芽在冰原上遇到一只迷路的种子精灵。跟着它飞过的地方学习编程，最后带它回到天树。点首页插画可以读每章的小故事。

首页、浮岛航线和选关页播放[《云端启航》](assets/music/cloud_voyage.mp3)。进入关卡或独立练习后，音乐渐变为[《小芽的思考时间》](assets/music/quiet_thinking.mp3)。两首纯音乐均由 MiniMax Music 3.0 生成，随游戏离线播放。连续换关时音乐不会重新开始。

在观景崖上点一下小芽，他会挥手打招呼。把鼠标停在浮岛上，小芽会抬手指路，种子精灵会飞向那座岛。点击浮岛或章名进入选关。

日间航线包含前 11 章。按住鼠标左键拖动地图，或在 Android、iOS 上用单指滑动。向左滑前进一站，向右滑返回一站，轻轻拖动再松开会回到原位。也可用左右方向键和底部箭头翻页。点「AI 星光航线」可在同一页查看第 12 至 14 章。

进入章节后，沿吊桥浏览 3D 浮岛，每座岛对应一关。点顶端的章名切换章节，点小节名直接跳转。每屏最多显示五关，左右拖动可跨小节翻页。鼠标停在岛上或轻点带锁的关卡，可预览任务与立体路线，绿色表示起点，金色表示信标，紫色表示晶体。点已解锁的浮岛即可挑战，返回章节会保留所在页。

主场景通过 [SkyRoute.tscn](scenes/SkyRoute.tscn) 加载 3D 航线。小芽的[本地模型](assets/characters/xiaoya/xiaoya.glb) 根据[正面原画](art-source/xiaoya/xiaoya-front.png)和[三视图](art-source/xiaoya/xiaoya-turnaround.png)制作，在项目根目录执行 `python3 tools/build_xiaoya.py` 可重新生成。GLB 内嵌纹理，原画不单独打包。模型由 9 个网格部件组成，`scripts/route_world.gd` 按节点名称控制挥手和指路动作。可在场景的 `World` 节点更换 `hero_scene`，新模型需以脚底为原点、面向 +Z，高约 1.85 个单位。更换节点名称或骨架后需同步调整动作。

## 课程

图形化、Python、C++ 共用一套主线目录，每种模式各有 14 章、900 关，满分 2940 能量。主线按[快叮岛 Python 课程目录](https://coding.qq.com/joycode/chapterList/?level_pool_id=11&application_id=1)核对了各章和各节的关数。编程岛的题目、地图和程序由本项目独立设计。离线存档不与网站账号同步。

第 3 章包含四节主线，每节 20 关。原第 21 至 40 关保留在「可选加练」中，随时可以挑战。加练保存成绩，单独显示进度，不影响主线解锁与能量。原第 41 至 100 关现在对应主线第 21 至 80 关。所有旧题仍沿用原存档 ID。

| 章节 | 主题 | 各小节关数 | 合计 |
| --- | --- | --- | ---: |
| 雪芽初航 | 运动与转向 | 5 / 5 / 10 / 20 | 40 |
| 极光回廊 | 循环、环线、折线和 U 型路径 | 10 / 10 / 20 / 20 | 60 |
| 萤火藤林 | 变量与运算 | 20 / 20 / 20 / 20 | 80 |
| 火羽山口 | 分支结构 | 20 / 20 / 20 / 20 / 10 | 90 |
| 风铃花原 | 嵌套循环、载具和分支 | 20 / 20 / 10 / 20 | 70 |
| 鲸歌浅湾 | 等差、等比数列 | 20 / 20 / 20 / 20 | 80 |
| 云上花都 | 函数、循环和分支 | 20 / 20 / 20 / 20 / 20 | 100 |
| 风晶工坊 | 列表与递推 | 10 / 20 / 20 / 10 / 20 | 80 |
| 星盾要塞 | 函数参数 | 20 / 10 / 10 / 20 / 20 | 80 |
| 钟摆秘境 | 递归及优化 | 20 / 20 / 20 / 10 / 10 | 80 |
| 星河迷宫 | 侦测、广度与深度优先搜索 | 20 / 20 / 10 / 10 / 20 | 80 |
| 灯塔寻踪 | 框选和分类 | 4 / 6 / 5 / 5 | 20 |
| 观星雪塔 | 学习率和批次大小 | 5 / 5 / 5 / 5 | 20 |
| 天树归途 | 道路识别和综合调优 | 5 / 5 / 5 / 5 | 20 |

- Python 使用内置教学解释器，支持整数、条件、循环、函数、列表、递归和棋盘指令。单次运行限制为 512 行、5 万次求值预算和 512 个回放动作。代码在游戏内解释执行，无法导入外部 Python 库。
- 图形化模式每关提供中文积木。除自由搭建的首关外，可在「本关」栏选择候选项补充空位。支持拖动、调整顺序、选择空位、撤销与还原。
- C++ 支持课程所需的整型、条件、循环、函数、递归和 vector。引擎将受限教学片段转换为同一套动作指令，无需安装系统编译器。语言子集与标准 C++ 的功能有差异，辅助函数不计入学生代码行数。
- 三个模式各自记录模型和分数，可以从任一模式进入 60 个 AI 任务。独立练习不计入章节总数。
- 按任务说明收集晶体、喂食、拍摄、换乘或通过路标，抵达信标后结算。跳跃只用于裂缝。步行、跳跃和转向计步，乘车位移不计步。拖动可旋转场景，滚轮可缩放。重置可中断播放。
- 普通关完成得 1 点，代码行数与步数达标各加 1 点。AI 关按模拟准确率乘以 5 计基础分，另外两项各 1 点。每种模式分别保存每关历史最高能量。
- 前 11 章主线中有 84 道奖励关。选关页的金色标签会标出这些关卡。完成全部任务即可得 3 点能量，行数和步数只作记录。每章每十关安排一次奖励，第 8 章的第 2 次奖励在第 19 关。原有成绩保留，重玩可以刷新最高分。
- AI 实验室用本地绘制的样本模拟数据标注、调参和验证，评分来自框选重合度、类别和参数匹配。达到 60% 后点击应用模型，在终点调用本关模型。此过程不上传图片，不运行外部机器学习服务。
- 进度保存在 `user://progress.cfg`。原有第 1 章和第 2 章的关卡 ID 继续有效。第二章按主题重排，已通关的旧题可重玩，继续学习会补齐未完成的新题。编辑区草稿在本次运行期间按模式与关卡暂存。

## 程序调试

左侧 3D 场景与选章页共用小芽、种子精灵和对应章节的浮岛地标。绿色格是起点，金色星标是终点，紫色晶体可以收集。镜头可以水平连续转动 360°，俯仰范围为 16° 至 79°。旋转视角不会改变小芽的朝向或程序的坐标。

- 鼠标左键拖动环视，滚轮缩放。放大后按住右键平移，双击恢复视角。
- 触屏单指拖动环视，双指捏合缩放，放大后用双指平移。
- 右下角的按钮依次用于缩小、放大、恢复视角和展开场景。再次点击展开按钮可回到编辑器。运行和重置程序都会保留当前镜头，换关后自动重新取景。

点击「俯视坐标」可查看每格的内容、坐标与当前朝向，也可以在 3D 场景和俯视图间切换。执行时高亮当前代码或积木，点击「暂停」后可单步推进。Python 和 C++ 可以用 `print` 检查变量或位置。输出保留最多 64 行，每行 256 字符。C++ 语句需以分号结尾。

迷宫格子从左上角的 (0, 0) 开始，x 向右增加，y 向下增加。地图层号为 1。以下为 Python 用法。

| 示例 | 含义 |
| --- | --- |
| `can_pass(2)` | 前方连续两格能否通过 |
| `can_pass_direction("left", "car0")` | 当前朝向左侧能否通行 |
| `can_pass_coordinate(1, 0, 1, "car0")` | 指定格能否通行 |
| `get_coordinates("score0")` | 第一枚晶体的位置，编号按初始地图从上到下、同行从左到右 |
| `get_orientation()` | 当前朝向，使用 east、south、west、north |
| `predict_forward_coordinates()` | 预测前方一格的坐标 |
| `check_location(1, 0, 1)` | 查询格子内容，例如 score、gap、road 或 goal |

## 运行与验证

以下命令在项目根目录运行。macOS 上可用 `/Applications/Godot.app/Contents/MacOS/Godot` 替换 `godot`。首次检出先导入资源。

```bash
godot --headless --path . --import
godot --path .
```

测试使用独立临时存档。全量场景测试应回放 920 关，结算主线 900/900 关、2940/2940 能量，并验证 20 道加练的读档。

```bash
godot --headless --path . -s tools/test_program.gd
godot --headless --path . -s tools/test_sensors.gd
godot --headless --path . -s tools/test_cpp_course.gd
godot --headless --path . --fixed-fps 60 -s tools/test_block_course.gd
godot --headless --path . -s tools/verify_campaign.gd
godot --headless --path . -s tools/verify_walkthrough.gd
godot --headless --path . -s tools/verify_ai_lab.gd
godot --headless --path . --fixed-fps 60 -s tools/smoke_ai_lab.gd
godot --headless --path . --fixed-fps 60 -s tools/smoke_navigation.gd
godot --headless --path . --fixed-fps 60 -s tools/smoke_guide.gd
godot --headless --path . --fixed-fps 60 -s tools/smoke_music.gd
godot --headless --path . --fixed-fps 60 -s tools/smoke_sky_route.gd
godot --headless --path . --fixed-fps 60 -s tools/smoke_chapter_trail.gd
godot --headless --path . --fixed-fps 60 -s tools/smoke_board_orbit.gd -- --all
godot --headless --path . --fixed-fps 60 -s tools/smoke_campaign.gd -- --mode blocks --all
godot --headless --path . --fixed-fps 60 -s tools/smoke_campaign.gd -- --mode python --all
godot --headless --path . --fixed-fps 60 -s tools/smoke_campaign.gd -- --mode cpp --all
```

- `verify_walkthrough.gd` 从地图独立复核动作、道具和填空。追加 `-- --report /tmp/walkthrough.csv` 可导出含 920 行明细的课程报告。
- `verify_campaign.gd` 检查 920 个编号、分节、题目字段、地图和参考解是否一致，重放常规关 C++ 基础指令，检查误判通关与未达标模型。
- `smoke_campaign.gd` 实例化主场景、代码编辑器、3D 棋盘、AI 面板和结算界面。省略 `--all` 时运行每章主线首尾和加练末关。把 `--all` 换成 `--level 3 40` 可单独回放第 3 章主线第 40 关。第 3 章的编号 81 至 100 对应加练 1 至 20。无头回放检查逻辑与动画位置，不做逐帧像素比较。
- `test_chapter_art.gd` 检查每章插画的裁切范围、比例、像素和三种语言的标题与简介。
- `smoke_sky_route.gd` 逐一点击 14 座浮岛的屏幕投影位置，验证选章、小芽挥手、精灵引路、课程切换和返回首页。翻页测试覆盖鼠标、触屏、方向键、中途取消、边界回弹和触摸模拟鼠标时的重复输入。
- `smoke_chapter_trail.gd` 检查 [3D 选关场景](scenes/ChapterTrail.tscn) 的关卡投影、鼠标与触摸翻页、锁定限制及返回位置，在演示模式逐一点击并核对 920 个入口。
- `smoke_board_orbit.gd` 验证闯关镜头、地图缩放、触屏手势、俯视坐标和运行后的视角。带 `--all` 时逐关检查全部 920 关的模型、地标和各角度下的路线取景。
- `test_player_profiles.gd` 检查档案创建、口令校验和路径隔离。`smoke_landing.gd` 通过界面点击验证三语轮播、选章、注册、登录与游客存档切换。
- `smoke_navigation.gd` 测试点选、跳转、失败重试、成绩隔离和存档迁移。AI 界面鼠标测试在 `smoke_ai_lab.gd` 中。
- `smoke_music.gd` 检查两首曲子的循环设置、连续播放、切页淡化、顶栏开关与重启后的静音状态。
- `smoke_guide.gd` 检查旁白文件和界面联动，依次验证跳过、静音、重听、首关三种课程、失败重试、实验室和演示模式。

## Android 横屏操作

- 手机和平板支持两个横屏方向。首页封面、章节预览、航线和选关页都可以左右滑动。棋盘支持单指环视、双指缩放，放大后可双指平移。
- 图形化模式从空白处上下滑动浏览长程序，拖动积木可以排序。点前进积木的数字，再用减一、加一或数字键盘改步数。
- Python 和 C++ 可以连点指令卡。点编辑区或「全屏编写」打开键盘，上方可输入括号、缩进和换行。点「完成」或按系统返回键可收起键盘，保留编辑内容和撤销记录。
- 系统返回键优先关闭弹窗、实验室或放大视图。退出训练区后会回到当前章节的原页。

运行 `godot --headless --path . --fixed-fps 60 -s tools/smoke_android_layout.gd -- --all` 可在桌面检查三种课程各 920 关的训练区布局，并抽检其他宽高比。省略 `-- --all` 只检查代表关卡。测试使用临时存档和模拟键盘高度。

在 Android 虚拟机上复测时，关闭虚拟机的硬件键盘，分别用 1600×720、1280×720 和 1280×960 横屏运行下方的 ARM64 测试包。检查「完成」是否避开系统导航栏，切换课程后试用积木步数、代码填空和实验室，再从结算页逐级返回首页。

## Android 和 Web 加固发布

本机已配置密钥和专用模板时，在工程根目录运行以下命令。需要 Python 3.9+ 和 Godot 4.7.2。脚本依次尝试 `GODOT` 环境变量、PATH 中的 `godot` 和 macOS 的 Godot.app。

```bash
# 同时生成 Web 和使用本机调试证书签名的 Android 测试包
python3 tools/release/build.py all --test-sign

# 单独发布 Web，或使用正式签名生成 Android APK
python3 tools/release/build.py web
python3 tools/release/build.py android --full
```

结果写入 `dist/<平台>-<时间>/`，也可用 `--out` 指定新的目录。用 HTTP 服务打开其中的 `web/`。Android 仅构建 arm64-v8a，正式签名需在本机或 CI 设置 `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`、`GODOT_ANDROID_KEYSTORE_RELEASE_USER` 和 `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`。未指定 `--test-sign` 时不会改用调试证书。测试包使用本机 `~/.android/debug.keystore`，仅供测试。

编辑器运行及 Debug 导出仍使用原脚本和官方模板，不含发布保护。根目录预设中的 `encrypt_pck=false` 用于调试，Release 模板路径保留给加固流程，直接点击普通 Release 导出会因缺少模板而停止。**正式发布使用上面的构建命令**。旧安装包和历史导出不会自动更新。

1. 构建脚本复制游戏到独立临时目录，随机重命名内部标识符，保留公开接口、引擎回调、场景引用、字符串和教学代码。开发源码保持可读。每次验证 920 个关卡编号和三种语言的代表关卡，加 `--full` 可在混淆后的副本回放全部 2760 个场景。
2. 临时预设强制使用压缩二进制脚本、`encrypt_pck=true`、`encrypt_directory=true` 和全文件过滤器 `*`。密钥通过进程环境传给 Godot。导出后核对引擎文件，并用 Godot 逐项读取加密目录和资源。缺少密钥、模板不匹配、脚本未压缩、资源漏加密或夹带测试脚本都会阻止交付。
3. 保护范围是 Web PCK 和 Android 稀疏 PCK。网页启动文件、图标和浏览器单独播放的教学视频仍是公开资源。运行时必须具备读取 PCK 的能力。混淆和加密可提高直接提取成本，无法使已经公开的源码保密，也不代替服务端授权。

### 新机器首次构建模板

私有目录默认位于 `~/.config/program-island/`，可通过 `SPROUT_PRIVATE_DIR` 指向项目外的私有目录，目录权限为 700。安全备份其中的 `release.gdkey` 和匹配的模板。已有备份时恢复目录即可，密钥文件权限为 600。仅在首次创建密钥时执行 `init`，不会覆盖旧文件。

```bash
python3 tools/release/templates.py init
python3 tools/release/templates.py all --source ~/Downloads/godot-4.7.2-stable.tar.xz
```

使用 [Godot 官方 4.7.2 源码压缩包](https://github.com/godotengine/godot/releases/download/4.7.2-stable/godot-4.7.2-stable.tar.xz)，脚本核对 SHA-512 后在私有临时目录编译。需安装 SCons，Web 需启用 Emscripten 环境，Android 需设置 `ANDROID_HOME`，安装 NDK 29.0.14206865 和同版官方 Android 导出模板。可将 `all` 换为 `web` 或 `android` 单独编译。非 macOS 环境用 `--android-base` 指定官方 `android_release.apk`。本项目使用 GLES3、单线程 Web 及 ARM64 Android，升级 Godot 或增加引擎模块后需要重新核对模板及验证器。

运行构建回归测试用 `SPROUT_TEST_APK=1 python3 -B -m unittest discover -s tools/release -v`。测试在临时目录生成独立密钥。

## 开发入口

`scripts/ice_chapter.gd` 统一管理关号和章节。`antarctic_chapter.gd`、`antarctic_crisis.gd` 定义前两章。`course_content.gd` 和 `content/` 定义其余常规关的程序模板、路线与迷宫。`ai_content.gd`、`ai_lab.gd` 与 `ai/` 负责 AI 教学。修改关卡时同时检查题干、起始代码、参考程序、目标步数和课程计数。

`lesson_parser.gd` 和 `lesson_runtime.gd` 解析并执行教学语言，`program.gd` 生成棋盘动作，`board.gd` 播放动作，`campaign_rules.gd` 负责判定和计分。`main.gd` 负责导航、编辑和进度。

字体 `assets/fonts/NotoSansSC.ttf` 使用 SIL Open Font License，许可证见同目录 `OFL-NotoSansSC.txt`。

棋盘的地形、环绕远景、物件和输入分别由 `board_terrain.gd`、`board_horizon.gd`、`board_props.gd` 和 `board_view.gd` 实现。旧版 BlueFin 模型仍可通过 `BlueFinTripoPreview.tscn` 单独预览，未绑骨的原模型保存在 `art-source/blue-fin/`。Web 和 Android 导出时会跳过旧模型、旧棋盘贴图、平面背景脚本、独立预览场景和测试工具。
