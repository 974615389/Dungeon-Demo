# 像素素材与开发记录

通过 Hugging Face 数据集 TMHS/free-game-dev-assets 的 Ninja Adventure 条目定位资源，核对 GitHub 目录与作者发布页。使用资源索引和公开精灵，未下载或训练模型权重。

- https://huggingface.co/datasets/TMHS/free-game-dev-assets/viewer/default/train?p=2
- https://github.com/TMHSDigital/Free-Game-Dev-Assets/blob/main/catalog/2d/ninja-adventure.md
- https://pixel-boy.itch.io/ninja-adventure-asset-pack
- https://github.com/pixel-boy/NinjaAdventure/tree/main/content/character

登记官 ninja_blue.png 和值守人员 samurai_blue.png 取自 Pixel-Boy / AAA 的 Ninja Adventure，CC0 1.0。原仓库路径分别为 content/character/ninja_blue/sprite.png 和 content/character/samurai_blue/sprite.png。未导入该仓库其他代码、音频或整套游戏。

四位主角、布洛克和宝箱由 Dungeon/pixels.gd 绘制。guild、ruins、caves、den 是本作生成的四张场景。beasts.png 是本作生成的六只魔物图集，按两行三列采样。运行时读取 Dungeon 内的副本。
