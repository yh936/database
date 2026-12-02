# 133848 plane：ref 影像

本数据集保存以下四个 ENVI 文件：

| 文件 | 字节数 | 说明 |
| --- | ---: | --- |
| ref | 64,681,951,968 | 影像数据主体 |
| ref.hdr | 28,029 | ENVI 头文件 |
| ref.aux.xml | 178,384 | 辅助元数据 |
| ref.enp | 262,783 | 显示金字塔 |

原始数据共 **64,682,421,164 字节（约 64.68 GB / 60.24 GiB）**。影像尺寸为 40,232 列 × 2,414 行 × 333 波段，数据类型为 16 位有符号整数，按 BIL 排列。

## 数据保存位置

大文件保存在本仓库的 [plane-ref-20261202 发布附件](https://github.com/yh936/database/releases/tag/plane-ref-20261202)，不随普通 git clone 或 git lfs pull 下载。仓库及附件保持私有，需要有读取权限的 GitHub 账号。

ref 按原始字节顺序分成 121 卷，各卷分别以 gzip 无损压缩，名称为 ref.part001.gz 至 ref.part121.gz。三个配套文件保留原名。请用脚本恢复完整 ref，影像软件无法直接读取这些分卷。

## 下载和恢复

准备 Git 和 Git Credential Manager，并登录有仓库权限的 GitHub 账号。下载本目录中的 Download-Restore-Plane.ps1 和 manifest.json，放在同一文件夹。也可以使用发布附件中同名的文件。

在 PowerShell 中进入脚本所在文件夹，然后运行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Download-Restore-Plane.ps1 -Destination F:\plane-restored
```

如果系统找不到 Git，可追加参数：

```powershell
-GitExe 'D:\浏览器下载\Git\cmd\git.exe'
```

默认将下载的压缩分卷放在目标目录旁的 plane-restored.parts 中，可以用 -PartsDirectory 指定其他磁盘。恢复文件需要约 64.69 GB 空间，压缩分卷还需要额外空间；预留 130 GB 可覆盖两者。

脚本通过 Git Credential Manager 获取凭据，不将令牌写入文件。它检查每个下载附件的 SHA-256，按顺序解压合并，并校验完整 ref 的 SHA-256。下载中断后可重新运行；已下载并校验通过的附件会跳过，未完成的单卷会重新下载。

目标目录中已有且内容相同的文件会跳过；同名文件内容不同时会报错，不会覆盖。原始四个文件保留在上传前的本地目录中。

恢复成功后，用 ENVI 等软件打开 ref.hdr。其他 FLAASH 中间文件未包含在本次上传中。

## 本次上传校验

发布数据附件共 124 个，压缩后实际存储约 25.57 GB（25,572,378,596 字节）。原始文件和每个压缩分卷的 SHA-256 见 manifest.json 与 SHA256SUMS.txt。
