#!/bin/bash
# DesktopFolders — Build & Package Script
# Usage: ./build-app.sh

set -e

cd "$(dirname "$0")"

echo "▸ 編譯中 (release)..."
swift build -c release 2>&1

echo "▸ 包裝 .app..."
rm -rf DesktopFolders.app
mkdir -p DesktopFolders.app/Contents/MacOS DesktopFolders.app/Contents/Resources

cp .build/release/DesktopFolders DesktopFolders.app/Contents/MacOS/

# Use existing icon if available, otherwise generate one
if [ -f Assets/AppIcon.icns ]; then
    cp Assets/AppIcon.icns DesktopFolders.app/Contents/Resources/AppIcon.icns
    echo "▸ 使用現有圖示 Assets/AppIcon.icns"
else
    echo "▸ 產生圖示..."
    python3 -c "
import struct, zlib, subprocess, os

def make_png(path, size):
    w, h = size, size
    raw = bytearray()
    cx, cy = w // 2, h // 2
    fw, fh = int(w * 0.82), int(h * 0.72)
    fx, fy = cx - fw // 2, cy - fh // 2 + int(h * 0.06)
    cr = max(w // 7, 8)
    lip_h = int(h * 0.18)
    lip_w = int(fw * 0.55)
    lip_x = fx
    lip_y = fy - lip_h + int(h * 0.02)
    for y in range(h):
        raw.append(0)
        for x in range(w):
            def irr(rx, ry, rw, rh, rr):
                rx, ry = int(rx), int(ry)
                rr = min(rr, rw // 2, rh // 2)
                if rx + rr <= x <= rx + rw - rr and ry <= y <= ry + rh: return True
                if ry + rr <= y <= ry + rh - rr and rx <= x <= rx + rw: return True
                for cx2, cy2 in [(rx+rr, ry+rr), (rx+rw-rr-1, ry+rr), (rx+rr, ry+rh-rr-1), (rx+rw-rr-1, ry+rh-rr-1)]:
                    if (x-cx2)**2+(y-cy2)**2 <= rr**2: return True
                return False
            in_body = irr(fx, fy, fw, fh, cr)
            in_lip = irr(lip_x, lip_y, lip_w, lip_h, cr)
            if in_body or in_lip:
                t = min(1, max(0, (y - fy + lip_h) / (fh + lip_h)))
                rv = int(70 + 30 * (1 - t))
                gv = int(150 + 40 * (1 - t))
                bv = int(250 - 20 * (1 - t))
                raw.extend([rv, gv, bv, 255])
            else:
                raw.extend([0, 0, 0, 0])
    def chunk(t, d):
        return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    with open(path, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(bytes(raw))) + chunk(b'IEND', b''))

base = '/tmp/_df_icon_1024.png'
make_png(base, 1024)
for s in [16, 32, 64, 128, 256, 512]:
    subprocess.run(['sips', '-z', str(s), str(s), base, '--out', f'/tmp/_df_icon_{s}.png'], capture_output=True)
os.makedirs('/tmp/_df.iconset', exist_ok=True)
mappings = [
    (16, 16, False), (16, 32, True),
    (32, 32, False), (32, 64, True),
    (128, 128, False), (128, 256, True),
    (256, 256, False), (256, 512, True),
    (512, 512, False), (512, 1024, True),
]
for disp_w, src_size, retina in mappings:
    src = f'/tmp/_df_icon_{src_size}.png' if src_size != 1024 else base
    suffix = '@2x' if retina else ''
    dst = f'/tmp/_df.iconset/icon_{disp_w}x{disp_w}{suffix}.png'
    subprocess.run(['cp', src, dst])
subprocess.run(['iconutil', '-c', 'icns', '/tmp/_df.iconset', '-o', '/tmp/_df_AppIcon.icns'], capture_output=True)
subprocess.run(['cp', '/tmp/_df_AppIcon.icns', 'DesktopFolders.app/Contents/Resources/AppIcon.icns'])
print('done')
" 2>&1
fi

# Info.plist
cat > DesktopFolders.app/Contents/Info.plist << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>LSUIElement</key>
    <true/>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleName</key>
    <string>DesktopFolders</string>
    <key>CFBundleDisplayName</key>
    <string>DesktopFolders</string>
    <key>CFBundleIdentifier</key>
    <string>com.desktopfolders.app</string>
    <key>CFBundleVersion</key>
    <string>0.1.0</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
</dict>
</plist>
PLIST

# Ad-hoc sign so it runs without gatekeeper warnings
codesign --force --deep --sign - DesktopFolders.app 2>&1

echo "▸ 打包為 DesktopFolders.zip..."
rm -f DesktopFolders.zip
ditto -c -k --sequesterRsrc --keepParent DesktopFolders.app DesktopFolders.zip

echo ""
echo "✅ 完成！"
echo "   📦 DesktopFolders.zip  ($(du -h DesktopFolders.zip | cut -f1))"
echo ""
echo "   分享給朋友：直接給 DesktopFolders.zip"
echo "   自行安裝：解壓縮後把 .app 拖到 Applications"
echo "   第一次開：右鍵 → 開啟（因為沒有 Apple 開發者簽名）"
