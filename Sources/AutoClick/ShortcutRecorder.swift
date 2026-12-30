import SwiftUI

struct ShortcutRecorder: View {
    let model: AppModel

    var body: some View {
        Button {
            model.isRecording ? model.endRecording() : model.beginRecording()
        } label: {
            Text(model.isRecording ? "กดปุ่มที่ต้องการ…" : model.shortcut.display)
                .monospacedDigit()
                .frame(minWidth: 72)
        }
        .buttonStyle(.glass)
        .tint(model.isRecording ? .accentColor : nil)
        .help("คลิกเพื่อเปลี่ยนปุ่มลัด กด Esc เพื่อยกเลิก")
        .accessibilityLabel("ปุ่มลัด")
        .accessibilityValue(model.isRecording ? "กำลังรอปุ่มที่ต้องการ" : model.shortcut.display)
    }
}
