import DevServersCore
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: ServerStore
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .system
    @State private var isConfirmingKillAll = false
    @State private var listContentHeight: CGFloat = 0
    @State private var window: NSWindow?

    private static let maxListHeight: CGFloat = 440

    var body: some View {
        VStack(spacing: 0) {
            header
            if isConfirmingKillAll {
                killAllConfirmation
            }
            serverList
            footer
        }
        .padding(6)
        .frame(width: 420)
        .background(Rack.chassis)
        .environment(\.colorScheme, .dark)
        .fixedSize(horizontal: false, vertical: true)
        // MenuBarExtra(.window) 패널은 내용이 줄어도 스스로 줄어들지 않으므로 직접 창 크기를 맞춘다
        .background(WindowAccessor { if window !== $0 { window = $0 } })
        .background(HeightReader(RootHeightKey.self))
        .onPreferenceChange(RootHeightKey.self) { fitWindow(toContentHeight: $0) }
        .onAppear {
            store.refresh(force: true)
            store.refreshLoginItemStatus()
        }
        .onDisappear { isConfirmingKillAll = false }
    }

    // MARK: - Rack top (header)

    private var header: some View {
        HStack(spacing: 8) {
            Text("DEVSERVERS")
                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                .tracking(2.5)
                .foregroundStyle(Rack.engraved)
                .shadow(color: .black.opacity(0.8), radius: 0, y: -0.5)
            LCD(text: String(format: "%02dU", store.servers.count))
            Spacer()
            Button {
                store.refresh(force: true)
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(HardwareButtonStyle())
            .help("Refresh")

            Button("Stop all") { isConfirmingKillAll = true }
                .buttonStyle(HardwareButtonStyle(tint: Rack.red))
                .disabled(store.servers.isEmpty)
                .help("Stop every server")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .modifier(Faceplate())
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private var killAllConfirmation: some View {
        VStack(spacing: 0) {
            HazardStripe().frame(height: 4)
            HStack(spacing: 8) {
                LED(color: Rack.amber, isOn: true)
                Text("Stop all servers (\(store.servers.count))?")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Rack.amber)
                Spacer()
                Button("Cancel") { isConfirmingKillAll = false }
                    .buttonStyle(HardwareButtonStyle())
                Button("Stop all servers") {
                    store.terminateAll()
                    isConfirmingKillAll = false
                }
                .buttonStyle(HardwareButtonStyle(tint: Rack.red, isProminent: true))
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color(red: 0.16, green: 0.12, blue: 0.04))
        }
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .padding(.top, 3)
    }

    // MARK: - Rack units

    @ViewBuilder
    private var serverList: some View {
        if store.servers.isEmpty {
            RackUnit {
                HStack(spacing: 10) {
                    VentSlots(count: 5)
                    (store.showAll ? Text("EMPTY SLOT · No listening processes") : Text("EMPTY SLOT · No node servers running"))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(Rack.engraved)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    VentSlots(count: 5)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 14)
            }
            .padding(.vertical, 3)
        } else {
            ScrollView {
                VStack(spacing: 3) {
                    ForEach(store.servers) { server in
                        ServerRow(server: server, isTerminating: store.terminating.contains(server.pid))
                    }
                }
                .padding(.vertical, 3)
                .background(HeightReader(ListHeightKey.self))
                .onPreferenceChange(ListHeightKey.self) { listContentHeight = $0 }
            }
            .scrollIndicators(.never)
            // ScrollView 는 가용 공간만큼 늘어나므로 내용 높이로 명시 (최대 maxListHeight)
            .frame(height: min(max(listContentHeight, 1), Self.maxListHeight))
        }
    }

    private func fitWindow(toContentHeight height: CGFloat) {
        guard let window, height > 0 else { return }
        var frame = window.frame
        let currentHeight = window.contentRect(forFrameRect: frame).height
        let delta = height - currentHeight
        guard abs(delta) >= 1 else { return }
        // 메뉴바에 붙은 위쪽 가장자리는 고정하고 아래로 늘이거나 줄인다
        frame.size.height += delta
        frame.origin.y -= delta
        window.setFrame(frame, display: true, animate: false)
    }

    // MARK: - Rack base (footer)

    private var languageMenu: some View {
        Menu {
            Picker(selection: Binding(get: { language }, set: { newValue in
                language = newValue
                newValue.applyToNextLaunch()
            })) {
                Text("System language").tag(AppLanguage.system)
                Divider()
                ForEach(AppLanguage.allCases.filter { $0 != .system }) { option in
                    Text(verbatim: option.nativeName).tag(option)
                }
            } label: {
                EmptyView()
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "globe")
                    .font(.system(size: 10, weight: .bold))
                Text(verbatim: language.badge)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1)
            }
            .foregroundStyle(Rack.engraved)
        }
        .menuStyle(.button)
        .buttonStyle(HardwareButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Language")
    }

    private var footer: some View {
        HStack {
            Toggle("ALL PROCS", isOn: $store.showAll)
                .toggleStyle(RockerToggleStyle())
                .help("Also show processes that aren't node")
            Toggle("LOGIN", isOn: Binding(get: { store.launchAtLogin }, set: { store.setLaunchAtLogin($0) }))
                .toggleStyle(RockerToggleStyle())
                .padding(.leading, 10)
                .help(store.loginItemNeedsApproval
                    ? LocalizedStringKey("Turned off in System Settings › Login Items · click to allow it there")
                    : LocalizedStringKey("Launch DevServers when you log in"))
            Spacer()
            languageMenu
            // 서버 전원(초록 ⏻)과 헷갈리지 않도록 앱 종료는 회색 ⏏ + QUIT 각인
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "eject.fill")
                        .font(.system(size: 10, weight: .bold))
                    Text("QUIT")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1)
                }
                .foregroundStyle(Rack.engraved)
            }
            .buttonStyle(HardwareButtonStyle())
            .keyboardShortcut("q")
            .help("Quit DevServers (⌘Q) · running servers keep running")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .modifier(Faceplate())
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

// MARK: - Port LCD

/// 포트 LCD 창. 클릭하면 브라우저로 열고, 오른쪽 클릭하면 주소를 복사하는 메뉴가 뜬다.
struct PortDisplay: View {
    @EnvironmentObject private var store: ServerStore
    let server: DevServer
    let port: Int
    @State private var isShowingCopied = false
    @State private var copiedResetTask: Task<Void, Never>?

    var body: some View {
        let portText = String(port)
        let localURL = "http://localhost:\(portText)"

        Button { store.openInBrowser(port: port) } label: {
            // 글자 수가 달라도 폭이 흔들리지 않도록 원래 포트 텍스트 자리를 유지한다
            LCD(text: ":\(portText)")
                .opacity(isShowingCopied ? 0 : 1)
                .overlay { if isShowingCopied { LCD(text: "COPIED").fixedSize() } }
        }
        .buttonStyle(.plain)
        .help("Open http://localhost:\(portText)\nRight-click to copy the address")
        .contextMenu {
            Button("Copy \(localURL)") { copy(localURL) }

            if let address = store.networkAddress {
                let networkURL = "http://\(address):\(portText)"
                if server.networkPorts.contains(port) {
                    Button("Copy \(networkURL)") { copy(networkURL) }
                } else {
                    // localhost 에서만 듣는 서버는 다른 기기에서 열리지 않으므로 복사 대신 이유를 보여준다
                    Button("Network address unavailable · listening on localhost only (start with --host)") {}
                        .disabled(true)
                }
            }

            Divider()
            Button("Open in browser") { store.openInBrowser(port: port) }
        }
    }

    private func copy(_ text: String) {
        store.copyToClipboard(text)
        isShowingCopied = true
        copiedResetTask?.cancel()
        copiedResetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            isShowingCopied = false
        }
    }
}

// MARK: - Server row (1U)

struct ServerRow: View {
    @EnvironmentObject private var store: ServerStore
    let server: DevServer
    let isTerminating: Bool
    @State private var isHovering = false

    var body: some View {
        RackUnit {
            HStack(spacing: 10) {
                VStack(spacing: 6) {
                    PowerLED(isTerminating: isTerminating)
                    ActivityLED(cpu: server.cpu, isOn: !isTerminating)
                }
                .help(String(format: "CPU %.1f%%", server.cpu))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        // 이름이 길면 종류 배지 대신 이름 쪽이 줄어들며 끝에 말줄임(…) 표시
                        Text(server.projectName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.92))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .help("\(server.projectName)\n\(server.command)")
                        KindPlate(kind: server.kind, isNode: server.isNode)
                            .fixedSize()
                    }
                    HStack(spacing: 5) {
                        ForEach(server.ports, id: \.self) { port in
                            PortDisplay(server: server, port: port)
                        }
                        Text("PID \(String(server.pid))")
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(Rack.engraved.opacity(0.7))
                    }
                }

                Spacer(minLength: 4)
                VentSlots(count: 4)
                actions
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            // 하이라이트 레이어가 버튼 위를 덮어 클릭을 가로채지 않도록 히트 테스트에서 제외
            .overlay(Color.white.opacity(isHovering ? 0.03 : 0).allowsHitTesting(false))
        }
        .opacity(isTerminating ? 0.6 : 1)
        .onHover { isHovering = $0 }
    }

    private var actions: some View {
        HStack(spacing: 4) {
            Button {
                if let port = server.ports.first { store.openInBrowser(port: port) }
            } label: { Image(systemName: "safari") }
                .buttonStyle(HardwareButtonStyle(isSquare: true))
                .disabled(server.ports.isEmpty)
                .help("Open in browser")

            Button { store.revealInFinder(server) } label: { Image(systemName: "folder") }
                .buttonStyle(HardwareButtonStyle(isSquare: true))
                .disabled(server.cwd == nil)
                .help("Reveal in Finder\n\(server.displayPath)")

            PowerButton(help: "Stop server") { store.terminate(server) }
                .disabled(isTerminating)
        }
    }
}
