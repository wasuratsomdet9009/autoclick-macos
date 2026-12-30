<img src="docs/hero.png" alt="AutoClick คลิกแทนคุณด้วยปุ่มลัดปุ่มเดียว">

# AutoClick

แอป auto click สำหรับ Mac และ Windows เริ่มและหยุดด้วยปุ่มลัดที่ตั้งเอง ฟรีและเปิดซอร์ส

*A free, open source auto clicker for macOS and Windows with a custom global shortcut. The interface is in Thai.*

## ดาวน์โหลด

| ระบบ | ไฟล์ | สถานะ |
|---|---|---|
| **Mac** macOS 26 ขึ้นไป (Apple silicon และ Intel) | [AutoClick-mac.zip](https://github.com/wasuratsomdet9009/autoclick-macos/releases/latest/download/AutoClick-mac.zip) | ใช้งานได้ |
| **Windows** 10 และ 11 (64 บิต) | [AutoClick-windows-beta.exe](https://github.com/wasuratsomdet9009/autoclick-macos/releases/latest/download/AutoClick-windows-beta.exe) | รุ่นทดลอง ยังไม่เคยทดสอบบน Windows จริง |

**สารบัญ:** [ติดตั้งบน Mac](#ติดตั้งบน-mac) · [ติดตั้งบน Windows](#ติดตั้งบน-windows) · [เริ่มใช้ใน 3 ขั้น](#เริ่มใช้ใน-3-ขั้น) · [ตั้งค่าเพิ่มเติม](#ตั้งค่าเพิ่มเติม) · [แก้ปัญหา](#แก้ปัญหา)

## ติดตั้งบน Mac

1. แตกไฟล์ zip แล้วลาก **AutoClick** ไปไว้ใน **Applications**
2. เปิดแอป ครั้งแรก macOS จะเตือนและไม่ยอมเปิด เพราะแอปนี้ไม่ได้ผ่านการรับรอง (notarize) จาก Apple ถ้าต้องการใช้ต่อ ไปที่ **System Settings > Privacy & Security** แล้วกด **Open Anyway**
3. ไปที่ **System Settings > Privacy & Security > Accessibility** แล้วเปิดสวิตช์ **AutoClick** macOS ต้องใช้สิทธิ์นี้เพื่อให้แอปคลิกแทนคุณ แอปจะเปิดตัวเองใหม่เมื่อได้สิทธิ์

<img src="docs/permission.png" alt="ภาพจำลอง: ปุ่ม Open Anyway ใน Privacy & Security และสวิตช์ AutoClick ใน Accessibility">

## ติดตั้งบน Windows

> [!WARNING]
> รุ่นทดลอง โค้ด build ผ่านแล้ว แต่ยังไม่เคยเปิดใช้บน Windows จริง อาจมีบางส่วนไม่ทำงาน ถ้าเจอปัญหา [แจ้งได้ที่นี่](https://github.com/wasuratsomdet9009/autoclick-macos/issues)

1. ดาวน์โหลด `AutoClick-windows-beta.exe` ไม่ต้องติดตั้งอะไรเพิ่ม
2. ดับเบิลคลิกเพื่อเปิด Windows อาจเตือนว่าไม่รู้จักผู้พัฒนา เพราะไฟล์นี้ไม่ได้เซ็นด้วยใบรับรอง ถ้าต้องการเปิด กด **More info** แล้วกด **Run anyway**

ใช้งานเหมือนบน Mac ต่างกันที่ปุ่มลัดเริ่มต้นคือ `Ctrl+Alt+C` ภาพในคู่มือนี้ถ่ายจาก Mac

## เริ่มใช้ใน 3 ขั้น

1. เปิดแอปที่ต้องการคลิก แล้ววางเมาส์ตรงจุดที่จะคลิก
2. กดปุ่มลัด `⌃⌥C` (Control + Option + C) เพื่อเริ่ม
3. กดปุ่มเดิมอีกครั้งเพื่อหยุด

<img src="docs/run.png" alt="ระหว่างคลิก หน้าต่างแสดงจำนวนคลิก และมีป้ายขึ้นด้านบนของจอเมื่อเริ่มและเมื่อหยุดอัตโนมัติ">

ปิดหน้าต่าง AutoClick ได้ แอปยังอยู่บน menu bar (Mac) หรือถาดไอคอนข้างนาฬิกา (Windows) และปุ่มลัดยังใช้ได้

## หน้าจอหลัก

<img src="docs/overview.png" alt="ส่วนต่าง ๆ ของหน้าจอหลัก 1 ตัวเลขใหญ่ 2 ความเร็ว 3 ปุ่มลัด 4 ปุ่มเมาส์ 5 แบบคลิก 6 ใช้กับ 7 เริ่มคลิก">

## ตั้งค่าเพิ่มเติม

### เปลี่ยนปุ่มลัด

<img src="docs/shortcut.png" alt="คลิกที่ช่องปุ่มลัด แล้วกดปุ่มที่ต้องการ">

- ปุ่มทั่วไปต้องกดร่วมกับ `⌘` `⌃` หรือ `⌥` (Windows: `Ctrl` `Alt` หรือ `Win`) ส่วน `F1`–`F20` ใช้เดี่ยว ๆ ได้
- กด `Esc` เพื่อยกเลิก
- เลี่ยงปุ่มที่ใช้บ่อย เช่น `⌘C` เพราะ AutoClick จะรับปุ่มนั้นแทนแอปอื่น

### กำหนดความเร็วเอง

<img src="docs/speed.png" alt="เลือกกำหนดเอง แล้วลากแถบหรือพิมพ์ตัวเลข 0.1 ถึง 200">

### ใช้กับบางแอปเท่านั้น

<img src="docs/apps.png" alt="เลือกเฉพาะที่เลือก แล้วกดเพิ่มแอป">

AutoClick จะคลิกแค่ในแอปที่อยู่ในรายการ ตอนยังไม่ได้เริ่ม แอปอื่นจะใช้ปุ่มลัดเดียวกันนี้ได้ตามปกติ

## แก้ปัญหา

| อาการ | วิธีแก้ |
|---|---|
| กดเริ่มแล้วไม่คลิก (Mac) | เช็กว่าเปิดสวิตช์ AutoClick ใน Accessibility แล้ว ถ้าเปิดอยู่ ให้ปิดแล้วเปิดแอปใหม่ |
| ขึ้นว่า "พร้อมแล้ว" แต่ยังไม่คลิก | สลับไปแอปที่จะคลิก ถ้าเลือก "เฉพาะที่เลือก" ไว้ แอปนั้นต้องอยู่ในรายการ |
| กดปุ่มลัดแล้วไม่มีอะไรเกิดขึ้น | แอปที่เปิดอยู่อาจไม่ได้อยู่ในรายการ หรือปุ่มนั้นถูกแอปอื่นใช้ ลองเปลี่ยนปุ่ม |
| หยุดเองระหว่างใช้ | มีแอปอื่นขึ้นมาอยู่ข้างหน้า กลับไปแอปเดิมแล้วกดปุ่มลัดอีกครั้ง |
| คลิกไม่เข้าในโปรแกรมที่รันเป็น Administrator (Windows) | เปิด AutoClick แบบ Run as administrator ด้วย |

## ข้อจำกัด

- หยุดเองเมื่อสลับ**แอป** แต่ไม่รู้การสลับแท็บหรือหน้าต่างในแอปเดียวกัน
- บน Mac ตอนเล่นเกมเต็มจอ จังหวะอาจสะดุดได้ถึงราว 0.1 วินาที และใช้ CPU มากขึ้นที่ความเร็วสูง
- บางเกมและบริการห้ามใช้ auto click และอาจระงับบัญชี ตรวจกฎก่อนใช้

## Build เอง

**Mac** ต้องใช้ Xcode 26 ขึ้นไป

```bash
git clone https://github.com/wasuratsomdet9009/autoclick-macos.git
cd autoclick-macos
./build.sh
```

แอปจะอยู่ที่ `dist/AutoClick.app` ถ้าเครื่องไม่มีใบรับรอง Apple Development อาจต้องเปิดสิทธิ์ Accessibility ใหม่ทุกครั้งที่ build

**Windows** ต้องใช้ .NET SDK 10 (build จาก Mac ก็ได้)

```bash
dotnet publish windows/AutoClick -c Release -o out
```

`windows/SmokeTest` เป็นชุดทดสอบที่กดปุ่มและคลิกจริงบน Windows มันจะควบคุมหน้าจอระหว่างรัน

## License

[MIT](LICENSE)
