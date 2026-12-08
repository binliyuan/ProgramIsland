# 编程岛 / Program Island

一款面向青少年的编程启蒙闯关游戏，用 Godot 4.7 开发。玩家扮演南极科考员，
通过编写程序（图形化积木 / Python / C++）操控机器人完成科考任务。

## 功能

- **三套编程语言**：图形化积木、Python、C++，共用同一个执行引擎
- **两章共 80 关**：
  - 第一章「南极科考」40 关 — 顺序执行、转向、收集、载具移动
  - 第二章「南极危机」40 关 — 循环结构、折线路径、环线路径、U 型路径规划
- **科考装备机制**：跳跃越过冰裂缝、喂食企鹅、拍照记录、驾驶雪橇
- **五米原则**：企鹅栖息地及周围八格为禁行区，需要绕行
- **三星评价**：完成 1 星，代码行数达标 +1 星，步数达标 +1 星
- **3D 场景**：程序运行时左侧 3D 视口实时演示机器人动作

## 运行

需要 Godot 4.7 或更高版本。

```bash
# 编辑器打开
godot --path .

# 直接运行
godot --path . --quit-after 0
```

导出目标已配置 Android 与 Web。Web 导出后建议使用静态服务器托管（关闭了线程支持以兼容性优先）。

## 项目结构

```
scripts/
  main.gd              主入口：全部 UI 与页面切换（约 1200 行）
  level_builder.gd     关卡构建器：由参考解法反推地图（两章共用）
  antarctic_chapter.gd 第一章 40 关数据（纯声明）
  antarctic_crisis.gd  第二章 40 关数据（纯声明）
  ice_chapter.gd       章节调度器：两章的 id 空间与解锁链
  program.gd           解释器：解析并执行 Python 子集
  cpp_course.gd        C++ 语法翻译器（复用同一指令集）
  board.gd             3D 棋盘：地形、机器人骨骼动画、企鹅、雪橇
  block_workspace.gd   图形化积木编辑器
  run_result.gd        通关结算与三星展示

tools/
  verify_antarctic.gd  第一章验证：逐关执行参考解 + 可达性检查
  verify_crisis.gd     第二章验证
  smoke_two_chapters.gd 两章实机冒烟：真实实例化游戏并逐关通关

assets/                字体、角色模型、地图与关卡图
```

## 关卡数据的设计

关卡本身**不手写地图**，只声明参考解法（`ops`），地图、晶体、企鹅、
雪橇、裂缝全部由解法轨迹反推生成：

```gdscript
{"name": "冰桥直道", "ops": [loop(6, ["F:1"])]}
```

这样从结构上排除了「地图与参考答案对不上」的可能。项目早期手写地图的
版本中，40 关里有 14 关缺起点、多关撞墙。

## 验证

改关卡后建议跑一遍验证，两章应当都是 40/40：

```bash
godot --headless --script tools/verify_antarctic.gd
godot --headless --script tools/verify_crisis.gd
godot --headless --script tools/smoke_two_chapters.gd
```

## 授权

素材中 `assets/fonts/NotoSansSC.ttf` 使用 SIL Open Font License，
许可证见同目录 `OFL-NotoSansSC.txt`。
