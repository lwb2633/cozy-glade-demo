# 林间小筑 · Cozy Glade (Godot 4.3 原生移动端高规格切片)

这是一个专为移动端（Android Vulkan）打造的 **Godot 4.3 原生 3D 治愈系自由建造切片工程**。

## 核心技术与美术亮点
- **离线烘焙 PBR 贴图**：内含手绘风鱼鳞瓦（暖陶红 / 石板蓝）、中世纪斑驳石墙、灰泥墙面与橡木桁架的 **Albedo + Sobel 法线贴图（Normal Map）+ Roughness 贴图**。
- **吉卜力手绘叶片卡树冠（Foliage Cards）**：彻底告别几何球体树冠，采用带透明笔触的叶片簇贴图 + 球面外扩软法线着色器（`foliage_card.gdshader`），支持微风轻颤与日光透射。
- **弧形下垂童话屋顶**：通过 `SurfaceTool` 算法实时生成屋脊微弯、屋檐微翘的曲面屋顶。
- **原生移动端 Vulkan 着色器**：6,000 株 `MultiMesh3D` 风吹草海、带岸边动态白沫与菲涅尔天空反射的湖泊、带飘云与繁星的大气散射天空。
- **《林间小世界》招牌交互**：支持手机触控拖拽画石墙、绘石径，石径穿过石墙时自动变形为带拱顶石与摇曳暖光挂灯的石拱门。

---

## 方式一：零门槛云端自动打包 APK（电脑不用装任何软件）
1. 在 GitHub 上新建一个仓库（Public 或 Private 均可）。
2. 将本压缩包解压后的**全部文件**（注意包含 `.github` 文件夹）上传到仓库根目录。
3. 打开仓库顶部的 **Actions** 选项卡，点击 **Build Cozy Glade Android APK**，等待约 2~3 分钟编译完成。
4. 在编译记录最下方的 **Artifacts** 中下载 `CozyGladeDemo-Android-APK`，解压得到 `CozyGladeDemo-debug.apk`，传到安卓手机直接安装即可体验！

## 方式二：电脑本地直跑（最快）
1. 下载免费开源的 **Godot 4.3**（约 60MB，绿色免安装）：https://godotengine.org/download
2. 打开 Godot 4.3，点击「导入（Import）」，选择本工程里的 `project.godot`。
3. 点击右上角运行按钮（F5）即可立刻体验高帧率原生 3D 效果；如需导出 APK，在 `项目 -> 导出 -> Android` 中点击导出即可。
