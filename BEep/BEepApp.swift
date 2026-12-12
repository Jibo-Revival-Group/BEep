import SwiftUI

import EventKit
import UserNotifications

@main
struct BEepApp: App {
    @Environment(\.scenePhase) private var phase

    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: nil, queue: .main) { _ in
            Task { await Companion.shared.syncAll() }
        }
        UIDevice.current.isBatteryMonitoringEnabled = true
        for name in [UIDevice.batteryLevelDidChangeNotification, UIDevice.batteryStateDidChangeNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                Task { for robot in RobotFinder.load() { await Shared.reportPhoneBattery(to: robot) } }
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            Home()
                .preferredColorScheme(.dark)
                .tint(Color("AccentColor"))
                .onChange(of: phase) { phase in
                    if phase == .active { Task { await Companion.shared.syncAll() } }
                    if phase == .background { Companion.scheduleRefresh() }
                }
        }
        .backgroundTask(.appRefresh(Companion.refreshID)) {
            Companion.scheduleRefresh()
            await Companion.shared.syncAll()
        }
    }
}

struct Home: View {
    @StateObject private var finder = RobotFinder()
    @State private var path: [Robot] = []
    @State private var address = ""
    @State private var addError: String?
    @State private var converting = false
    @State private var remoteFor: Robot?
    @State private var remoteText = ""
    @State private var remoteError: String?
    // The simulator check sets this to photograph the home screen.
    @State private var opened = UserDefaults.standard.bool(forKey: "BEepStayHome")

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    robots
                    addByAddress
                    convert
                    Link("Made by 5x1 · 5x1.com", destination: URL(string: "https://5x1.com")!)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .bounceOnlyWhenTaller()
            .background(Theme.backdrop.ignoresSafeArea())
            .refreshable { finder.restart() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Robot.self) { RobotScreen(robot: $0) }
        }
        .overlay {
            if UserDefaults.standard.bool(forKey: "BEepWidgetPreview") { WidgetPreview() }
        }
        .sheet(isPresented: $converting) { ConvertView { finder.restart() } }
        .alert("Remote address", isPresented: Binding(get: { remoteFor != nil }, set: { if !$0 { remoteFor = nil } }), presenting: remoteFor) { robot in
            TextField("https://jibo.example.com", text: $remoteText)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Save") {
                Task {
                    if let problem = await finder.setRemote(remoteText, for: robot) {
                        remoteError = problem
                        remoteFor = robot // show it again with the problem
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { robot in
            Text(remoteError ?? "BEep uses this when it can't reach \(robot.name) on your Wi-Fi, such as BEacon through a VPN like Tailscale or your own HTTPS address. BEacon has no password, so don't put it on the open internet. Leave empty to remove it.")
        }
        .onAppear {
            finder.start()
            // The simulator check opens the converter straight away (a sheet can't start presented).
            if ConvertView.testArgument("BEepConvert") != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { converting = true }
            }
            autoOpen(finder.robots)
        }
        .onChange(of: finder.robots) { autoOpen($0) }
    }

    /// With one robot, skip this screen and open BEacon straight away (once per launch).
    private func autoOpen(_ robots: [Robot]) {
        if !opened, robots.count == 1, path.isEmpty { opened = true; path = robots }
    }

    private var header: some View {
        VStack(spacing: 8) {
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(height: 84)
                .shadow(color: Theme.accent.opacity(0.35), radius: 24)
            Text("BEep").font(.largeTitle.bold())
            Text("Your Jibo, in your pocket.").foregroundStyle(.secondary)
        }
        .padding(.top, 4) // more would make the home screen scroll by a little on smaller iPhones
    }

    private var robots: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your robots").font(.headline).padding(.leading, 4)
            ForEach(finder.robots) { robot in
                NavigationLink(value: robot) {
                    HStack(spacing: 14) {
                        Image("Logo").resizable().scaledToFit().frame(width: 34, height: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(robot.name).font(.body.weight(.semibold)).lineLimit(1)
                            Text(robot.host).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                    .padding(16)
                    .contentShape(RoundedRectangle(cornerRadius: 24))
                    .glass(in: RoundedRectangle(cornerRadius: 24), interactive: true)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Remote address…", systemImage: "globe") {
                        remoteText = robot.remote ?? ""
                        remoteError = nil
                        remoteFor = robot
                    }
                    Button("Forget \(robot.name)", systemImage: "trash", role: .destructive) {
                        finder.robots.removeAll { $0 == robot }
                    }
                }
            }
            if finder.robots.isEmpty {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Looking for Jibo on this Wi-Fi…").foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(16)
                .glass(in: RoundedRectangle(cornerRadius: 24))
            }
        }
    }

    private var addByAddress: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Add by IP address").font(.headline).padding(.leading, 4)
            HStack(spacing: 10) {
                TextField("192.168.1.20", text: $address)
                    .keyboardType(.decimalPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.leading, 6)
                Button("Add") { add() }
                    .prominentGlassButton()
                    .disabled(address.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(10)
            .glass(in: Capsule())
            Text(addError ?? "Jibo's IP address is in Settings › Wi-Fi on his screen.")
                .font(.footnote)
                .foregroundStyle(addError == nil ? Color.secondary : Color.red)
                .padding(.horizontal, 4)
        }
    }

    private var convert: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("New to 5x1?").font(.headline).padding(.leading, 4)
            Button { converting = true } label: {
                HStack(spacing: 14) {
                    Image(systemName: "arrow.triangle.2.circlepath").font(.title3).foregroundStyle(Theme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Convert a Jibo to 5x1").font(.body.weight(.semibold))
                        Text("For a modded Jibo: installs 5x1 over SSH.").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                }
                .padding(16)
                .contentShape(RoundedRectangle(cornerRadius: 24))
                .glass(in: RoundedRectangle(cornerRadius: 24), interactive: true)
            }
            .buttonStyle(.plain)
        }
    }

    private func add() {
        let host = address.trimmingCharacters(in: .whitespaces)
        addError = nil
        Task {
            if let robot = await finder.check(host) {
                address = ""
                path = [robot]
            } else {
                addError = "No Jibo with BEacon answered at \(host). Check the address and that your phone is on the same Wi-Fi."
            }
        }
    }
}

/// The battery widget's faces at their real sizes; shown only by the simulator check.
private struct WidgetPreview: View {
    @State private var battery = Shared.robots.first.flatMap(Shared.battery(for:))

    var body: some View {
        VStack(spacing: 24) {
            BatteryFace(battery: battery, size: .small)
                .padding(16)
                .frame(width: 170, height: 170)
                .background(Theme.backdrop, in: RoundedRectangle(cornerRadius: 22))
            BatteryFace(battery: battery, size: .circular)
                .frame(width: 76, height: 76)
                .background(.white.opacity(0.15), in: Circle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .task {
            await Companion.shared.syncAll()
            battery = Shared.robots.first.flatMap(Shared.battery(for:))
        }
    }
}
