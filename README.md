# AutoClick

แอป auto click สำหรับ macOS เริ่มและหยุดด้วยปุ่มลัดที่ตั้งเอง หน้าตาแบบ Liquid Glass

An auto clicker for macOS with a custom global shortcut and a Liquid Glass interface. The interface is in Thai.

<img src="docs/window.jpg" width="400" alt="หน้าต่าง AutoClick แสดงความเร็ว 10 ครั้งต่อวินาที">

## ทำอะไรได้

- **ปุ่มลัดตั้งเอง** ใช้ได้จากทุกแอป ค่าเริ่มต้นคือ `⌃⌥C`
- **ความเร็ว** ต่ำ 2, กลาง 10, สูงสุด 100 หรือกำหนดเอง 0.1–200 ครั้ง/วินาที
- **ปุ่มเมาส์** ซ้าย ขวา กลาง คลิกเดี่ยวหรือดับเบิลคลิก
- **เฉพาะแอปที่เลือก** ให้คลิกได้แค่ในแอปที่กำหนด
- **หยุดเองเมื่อสลับไปแอปอื่น**
- **ป้ายแจ้งเตือนบนจอ** เมื่อเริ่มและหยุด เห็นได้แม้เล่นเกมเต็มจอ

## ดาวน์โหลด

**Mac** (macOS 26 ขึ้นไป ทั้ง Apple silicon และ Intel): [AutoClick-mac.zip](https://github.com/wasuratsomdet9009/autoclick-macos/releases/latest/download/AutoClick-mac.zip)

1. แตกไฟล์ แล้วลาก AutoClick ไปไว้ใน Applications
2. เปิดแอป macOS จะเตือนว่าไม่รู้จักผู้พัฒนา เพราะแอปนี้ไม่ได้ผ่านการรับรอง (notarize) จาก Apple ถ้าต้องการเปิด ไปที่ System Settings > Privacy & Security แล้วกด **Open Anyway**
3. เปิดสวิตช์ **AutoClick** ใน System Settings > Privacy & Security > Accessibility แอปจะเปิดตัวเองใหม่เมื่อได้สิทธิ์

## Build เอง

ต้องใช้ Xcode 26 ขึ้นไป

```bash
git clone https://github.com/wasuratsomdet9009/autoclick-macos.git
cd autoclick-macos
./build.sh
cp -R dist/AutoClick.app /Applications/
```

ถ้าเครื่องไม่มีใบรับรอง Apple Development แอปจะถูกเซ็นแบบ ad-hoc และอาจต้องเปิดสิทธิ์ใหม่ทุกครั้งที่ build

## ข้อจำกัด

- รู้เฉพาะการสลับแอป ไม่รู้การสลับแท็บหรือหน้าต่างในแอปเดียวกัน
- ตอนมีเกมเต็มจอ macOS หน่วงแอปเบื้องหลัง แอปนี้ชดเชยให้ได้ความเร็วเฉลี่ยตามที่ตั้ง แต่จังหวะอาจสะดุดได้ถึงราว 0.1 วินาที และใช้ CPU มากขึ้น
- บางเกมและบริการห้ามใช้ auto click ตรวจกฎก่อนใช้

## License

[MIT](LICENSE)
