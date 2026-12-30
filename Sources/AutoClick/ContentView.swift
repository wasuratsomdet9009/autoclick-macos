import SwiftUI

extension Speed {
    var title: String {
        switch self {
        case .low: "ต่ำ"
        case .medium: "กลาง"
        case .max: "สูงสุด"
        case .custom: "กำหนดเอง"
        }
    }
}

struct ContentView: View {
    static let width: CGFloat = 400

    @Bindable var model: AppModel
    let onHeightChange: (CGFloat) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var motion: Animation? { reduceMotion ? nil : .smooth(duration: 0.3) }

    var body: some View {
        VStack(spacing: 20) {
            readout
            VStack(spacing: 14) {
                SpeedPicker(model: model)
                if model.speed == .custom {
                    CustomSpeed(cps: $model.customCPS).transition(.opacity)
                }
            }
            settings
            if !model.isTrusted { permission }
            startButton
        }
        .padding([.horizontal, .bottom], 24)
        .padding(.top, 40)
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        .animation(motion, value: model.speed)
        .animation(motion, value: model.isRunning)
        .animation(motion, value: model.isTrusted)
        .animation(motion, value: model.shortcutError)
        .animation(motion, value: model.onlyTargets)
        .animation(motion, value: model.targets)
        .onGeometryChange(for: CGFloat.self, of: \.size.height, action: onHeightChange)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var readout: some View {
        VStack(spacing: 2) {
            Text(model.isRunning ? model.clickCount.formatted() : model.cps.rateText)
                .font(.system(size: 64, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(model.isRunning || reduceMotion ? .identity : .numericText(value: model.cps))
            Text(caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var caption: String {
        if model.isWaiting { return "พร้อมแล้ว · จะเริ่มเมื่อสลับไปแอปที่จะคลิก" }
        return model.isRunning ? "คลิกแล้ว · \(model.cps.rateText) ครั้ง/วินาที" : "ครั้งต่อวินาที"
    }

    private var settings: some View {
        VStack(spacing: 0) {
            row("ปุ่มลัด") { ShortcutRecorder(model: model) }
            if let error = model.shortcutError {
                Text(error)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.bottom, 10)
            }
            Divider()
            row("ปุ่มเมาส์") {
                Picker("ปุ่มเมาส์", selection: $model.button) {
                    Text("ซ้าย").tag(MouseButton.left)
                    Text("ขวา").tag(MouseButton.right)
                    Text("กลาง").tag(MouseButton.middle)
                }
            }
            Divider()
            row("แบบคลิก") {
                Picker("แบบคลิก", selection: $model.isDouble) {
                    Text("เดี่ยว").tag(false)
                    Text("ดับเบิล").tag(true)
                }
            }
            Divider()
            row("ใช้กับ") {
                Picker("ใช้กับ", selection: $model.onlyTargets) {
                    Text("ทุกแอป").tag(false)
                    Text("เฉพาะที่เลือก").tag(true)
                }
            }
            if model.onlyTargets { TargetList(model: model).padding(.bottom, 12) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .padding(.horizontal, 16)
        .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 20))
    }

    private func row(_ title: String, @ViewBuilder control: () -> some View) -> some View {
        HStack {
            Text(title)
            Spacer()
            control().fixedSize()
        }
        .frame(height: 48)
    }

    private var permission: some View {
        HStack(spacing: 12) {
            Text("ยังคลิกไม่ได้ เปิดสวิตช์ AutoClick ในหน้า Accessibility ก่อน")
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("เปิดการตั้งค่า") { model.openTrustSettings() }
                .buttonStyle(.glass)
        }
    }

    private var startButton: some View {
        VStack(spacing: 10) {
            Button { model.toggle() } label: {
                Text(model.isRunning ? "หยุด" : "เริ่มคลิก")
                    .font(.title3.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .trailing) {
                        Text(model.shortcut.display).font(.body).opacity(0.8).accessibilityHidden(true)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.extraLarge)
            .tint(model.isRunning ? .red : .accentColor)

            Text("คลิกตรงตำแหน่งเมาส์ และหยุดเองเมื่อสลับไปแอปอื่น")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}

/// Four segments on a plain track; only the moving thumb is glass.
private struct SpeedPicker: View {
    let model: AppModel
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Speed.allCases, id: \.self) { speed in
                let selected = model.speed == speed
                Button { model.speed = speed } label: {
                    Text(speed.title)
                        .fontWeight(selected ? .semibold : .regular)
                        .foregroundStyle(selected ? Color.white : .primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .background {
                    if selected {
                        Color.clear
                            .glassEffect(.regular.tint(.accentColor).interactive(), in: .capsule)
                            .matchedGeometryEffect(id: "thumb", in: namespace)
                    }
                }
                .accessibilityLabel("ความเร็ว\(speed.title) \(model.cps(for: speed).rateText) ครั้งต่อวินาที")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(.quaternary.opacity(0.6), in: .capsule)
    }
}

private struct CustomSpeed: View {
    @Binding var cps: Double

    /// Log scale: slow rates get as much slider travel as fast ones.
    private var position: Binding<Double> {
        Binding(get: { log10(cps) }, set: { new in
            let value = pow(10, new)
            let step = value >= 10 ? 1 : value >= 1 ? 0.1 : 0.01
            cps = (value / step).rounded() * step
        })
    }

    private var interval: String {
        let seconds = 1 / cps
        return seconds >= 1 ? "\(seconds.rateText) วินาที" : "\((seconds * 1000).formatted(.number.precision(.fractionLength(0...1)))) ms"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Slider(value: position, in: log10(AppModel.customRange.lowerBound)...log10(AppModel.customRange.upperBound))
                    .accessibilityLabel("ความเร็วกำหนดเอง")
                    .accessibilityValue("\(cps.rateText) ครั้งต่อวินาที")
                TextField("ครั้งต่อวินาที", value: $cps, format: .number.precision(.fractionLength(0...2)))
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .frame(width: 60)
                Text("ครั้ง/วิ").foregroundStyle(.secondary)
            }
            Text("ห่างกัน \(interval) · ตั้งได้ 0.1 ถึง 200")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 4)
    }
}

/// The apps clicking is limited to.
private struct TargetList: View {
    let model: AppModel
    private let rowHeight: CGFloat = 32
    private let visibleRows = 4

    var body: some View {
        VStack(spacing: 8) {
            if model.targets.isEmpty {
                Text("ยังไม่ได้เลือกแอป จึงยังไม่คลิกที่ไหน")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if model.targets.count > visibleRows {
                ScrollView { rows }.frame(height: rowHeight * CGFloat(visibleRows))
            } else {
                rows
            }
            Menu("เพิ่มแอป") {
                ForEach(model.addableApps) { app in
                    Button(app.name) { model.addTarget(app) }
                }
                Divider()
                Button("เลือกจากเครื่อง…") { model.chooseTargetFromDisk() }
            }
            .menuStyle(.button)
            .buttonStyle(.glass)
            .fixedSize()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(model.targets) { app in
                HStack(spacing: 8) {
                    if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.id) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 22, height: 22)
                            .accessibilityHidden(true)
                    }
                    Text(app.name).lineLimit(1)
                    Spacer()
                    Button("ลบ") { model.removeTarget(app) }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("ลบ \(app.name)")
                }
                .frame(height: rowHeight)
            }
        }
    }
}
