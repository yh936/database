# 遥感影像数据

本仓库保存 GF5B_AHSI_E84.6_N43.1_20220803_004809_L10000182760 及其配套文件。数据采用 ENVI 格式；波段、投影和光谱元数据以 `.hdr` 文件为准。

`*_memmap.tmp` 为本次明确排除的临时文件，不包含在仓库中。

## 文件组织

- `GF5B/`：影像数据及配套文件。
- 约 3.72 GB 的无扩展名影像主体分成了 3 个二进制卷，保存在对应的 `.parts/` 目录。
- 分卷和较大的 `.ovr` 文件采用 Git LFS 保存。
- `manifest.json`：原始 7 个文件的字节数、SHA-256，以及各分卷的顺序、字节数和 SHA-256。
- `Restore-GF5B.ps1`：按顺序合并分卷，复制配套文件，并检查恢复后的 SHA-256。

分卷仅改变存储方式，合并恢复后与上传前的文件逐字节一致。源数据没有重新编码或压缩。

## 下载

请先安装 Git 和 Git LFS，然后在 PowerShell 中执行：

```powershell
git lfs install
git clone https://github.com/yh936/database.git
cd database
git lfs pull
```

这是私有仓库，需要使用有读取权限的 GitHub 账号登录。请通过 Git LFS 下载完整数据，不要仅将 LFS 指针文件当作影像使用。

## 恢复完整影像

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Restore-GF5B.ps1 -Destination D:\GF5B-restored
```

将 `D:\GF5B-restored` 改为所需输出目录，预留至少约 4.37 GB 空间。脚本同时兼容 Windows PowerShell 5.1 和 PowerShell 7。

脚本会保留仓库内的分卷，在目标目录生成原文件名的完整影像和配套文件。已有文件只有在大小和 SHA-256 都正确时才会跳过；不同内容的同名文件会触发错误，不会被覆盖。下载不完整或校验失败时脚本会报错。

恢复后，在支持 ENVI 格式的软件中打开 `.hdr` 文件读取影像。不要直接打开 `.part001` 等分卷。

## 133848 plane 数据集

另已保存约 64.68 GB 的 ref 影像及其三个配套文件。数据以无损压缩分卷保存在 [plane-ref-20261202 发布附件](https://github.com/yh936/database/releases/tag/plane-ref-20261202)，实际上传约 25.57 GB。

请阅读 [plane/README.md](plane/README.md)，使用其中的下载恢复脚本。此数据不随 git clone 或 git lfs pull 自动下载。原有 GF5B 数据与恢复方式见上文。
