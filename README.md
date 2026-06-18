# DesktopFolders

把任何資料夾變成桌面捷徑，一鍵切換顯示／隱藏。

![MenuBar Screenshot](https://img.shields.io/badge/macOS-14%2B-blue)
![License](https://img.shields.io/badge/license-MIT-green)

---

## 功能

### 核心功能

| 功能 | 說明 |
|------|------|
| **桌面捷徑** | 選取任意資料夾，在桌面上建立一個帶 ` →` 尾綴的替身，點兩下就開啟 |
| **一鍵開關** | 切換 MenuBar 圖示可以一次顯示或隱藏**所有**桌面捷徑 |
| **個別移除** | 每個捷徑旁邊有 ✕ 按鈕，可單獨移除 |
| **全部清除** | 「Remove All」一次清除清單中所有資料夾與桌面捷徑 |
| **拖曳排序** | 選單內的資料夾列表可以直接拖曳重新排列順序 |
| **開機自動啟動** | 開啟「Launch at Login」開關，登入 macOS 時自動啟動 |

### 技術特色

- **完全離線** — 不需要網路、不需要帳號、不會上傳任何資料
- **超輕量** — 記憶體 ~3 MB，CPU 閒置 0%
- **無追蹤** — 沒有 analytics、沒有 crash reporting、沒有第三方 SDK
- **自動清理** — App 丟垃圾桶後，下次登入自動清除所有遺留檔案

---

## 系統需求

- macOS 14 (Sonoma) 或更新版本
- Apple Silicon (M1/M2/M3/M4) 或 Intel
- 約 1 MB 磁碟空間

---

## 安裝

### 方法一：下載 Zip（推薦）

1. 下載 `DesktopFolders.zip`
2. 雙擊解壓縮（macOS 會自動解開）
3. 把 `DesktopFolders.app` 拖到 **Applications** 資料夾

```
DesktopFolders.zip  ──(解壓)──>  DesktopFolders.app  ──(拖曳)──>  /Applications/
```

4. 第一次開啟：對 `DesktopFolders.app` **按右鍵 → 開啟**
   - 因為這不是從 App Store 下載的，macOS Gatekeeper 會阻擋直接雙擊
   - 右鍵選單選「開啟」只會跳出一次，之後就可以正常雙擊開啟

![右鍵開啟說明](https://support.apple.com/library/content/dam/edam/applecare/images/en_US/macos/Big%20Sur/macos-big-sur-right-click-open.png)

### 方法二：從原始碼編譯

```bash
git clone <repo-url>
cd DesktopFolders
swift build -c release
```

編譯完成後，執行 `build-app.sh` 會自動產生 `DesktopFolders.app`：

```bash
./build-app.sh
```

---

## 第一次使用

1. 按一下 MenuBar 的 **📁 圖示**（在畫面右上角時鐘附近）
2. 把 **Show on Desktop** 開關打開
3. 點 **＋ Add Folder** 選擇一個資料夾
4. 回到桌面就會看到一個 `你的資料夾 →` 的捷徑
5. 把開關關掉就可以一次隱藏所有捷徑

### 常見情境

- **常用專案資料夾**：把 `~/Documents/Project` 加到桌面，不用每次在 Finder 裡翻半天
- **下載暫存區**：把 `~/Downloads` 加到桌面，快速存取
- **工作／個人切換**：不同工作階段可以開關不同資料夾組合

---

## 解除安裝

### 標準移除

```bash
# 把 App 丟到垃圾桶
rm -rf /Applications/DesktopFolders.app
```

或直接在 Finder 中把 `DesktopFolders.app` 拖到垃圾桶。

> **App 會自動清理所有遺留檔案**（config、launchd agent、login item、桌面捷徑）。  
> 如果馬上重新開機可以確保完全清除；如果不重開機，下次登入時 launchd agent 也會幫忙清除。

### 手動完整清除

如果希望**立刻**清除所有遺留檔案，可以執行：

```bash
# 1. 關閉 App（如果正在執行）
killall DesktopFolders 2>/dev/null

# 2. 移除 App
rm -rf /Applications/DesktopFolders.app

# 3. 移除 config 與 launchd agent
rm -rf ~/Library/Application\ Support/DesktopFolders
launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/com.desktopfolders.cleanup.plist 2>/dev/null
rm -f ~/Library/LaunchAgents/com.desktopfolders.cleanup.plist

# 4. 移除開機自動啟動
/usr/bin/osascript -e 'tell application "System Events" to delete every login item whose name is "DesktopFolders"' 2>/dev/null

# 5. 移除系統自動產生的殘留檔
rm -f ~/Library/Preferences/com.desktopfolders.app.plist
rm -rf ~/Library/Saved\ Application\ State/com.desktopfolders.app.savedState

# 6. 移除桌面捷徑與標記檔
rm -f ~/Desktop/.desktop-folders-active
find ~/Desktop -maxdepth 1 -type l -name '*\ →' -delete 2>/dev/null
```

---

## 更新版本

### 方法一：下載新版本 Zip（一般使用者）

1. 下載新版 `DesktopFolders.zip`
2. 解壓縮
3. **直接覆蓋** `/Applications/DesktopFolders.app`

```bash
# 或一行搞定
rm -rf /Applications/DesktopFolders.app && \
  unzip -o ~/Downloads/DesktopFolders.zip -d ~/Downloads && \
  cp -R ~/Downloads/DesktopFolders.app /Applications/
```

4. 重開 DesktopFolders（按一下 MenuBar 圖示就會重新載入）

### 方法二：從原始碼更新

```bash
cd DesktopFolders
git pull              # 拉取最新程式碼
swift build -c release        # 重新編譯
./build-app.sh                 # 重新打包
cp -R DesktopFolders.app /Applications/   # 覆蓋舊版
```

### 版本確認

MenuBar 選單最下方的版本號碼：
```
v0.1.0  [Launch at Login]  Quit
```

---

## 常見問題

### Q: 為什麼右鍵選「開啟」還是打不開？

到 **系統設定 → 隱私權與安全性**，往下滑看到「已封鎖「DesktopFolders」的開啟，因為它未被識別的開發者」，點 **仍要開啟**。

### Q: 捷徑跑到桌面哪裡去了？

捷徑會以 `資料夾名稱 →` 的格式出現在桌面上（例如 `Projects →`、`Downloads →`）。如果找不到，確認 MenuBar 選單裡的 **Show on Desktop** 開關是開啟狀態。

### Q: 可以同時顯示多個資料夾嗎？

可以。點「Add Folder」多次加入不同資料夾，所有捷徑會同時顯示在桌面上。

### Q: App 會收集我的使用資料嗎？

**完全不會。** DesktopFolders 沒有網路連線能力，沒有 analytics SDK，也不會寫任何 log。你的資料夾路徑只存在你電腦的 `~/Library/Application Support/DesktopFolders/config.json` 裡。

---

## 專案結構

```
DesktopFolders/
├── Package.swift                 # SwiftPM 設定檔
├── Sources/DesktopFolders/
│   ├── DesktopFoldersApp.swift   # App Entry Point (MenuBarExtra)
│   ├── ContentView.swift         # 主要 UI（選單內容）
│   ├── FolderStore.swift         # 資料管理、持久化、自動清理
│   ├── DesktopLinkManager.swift  # 桌面 Symlink 建立／移除引擎
│   └── Info.plist                # macOS 設定 (LSUIElement)
├── Assets/
│   └── AppIcon.icns              # App 圖示
└── build-app.sh                  # 打包腳本
```
