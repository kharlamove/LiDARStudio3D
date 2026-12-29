import SwiftUI

struct ContentView: View {
    @StateObject private var scanner = ScannerModel()
    @State private var shareURL: URL?
    @State private var showShare = false

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: "view.3d").font(.title2).foregroundStyle(.cyan)
                VStack(alignment: .leading) {
                    Text("app_name").font(.headline)
                    Text("app_subtitle").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }.padding(.horizontal)

            ScannerPreview(session: scanner.session)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(alignment: .topLeading) {
                    Label(scanner.isScanning ? "scan_recording" : "scan_ready",
                          systemImage: scanner.isScanning ? "record.circle" : "viewfinder")
                        .font(.caption.bold())
                        .padding(10)
                        .background(.black.opacity(0.65), in: Capsule())
                        .padding(12)
                }
                .padding(.horizontal)

            HStack {
                metric("stat_points", scanner.pointCount)
                metric("stat_vertices", scanner.vertexCount)
                metric("stat_faces", scanner.faceCount)
            }.padding(.horizontal)

            Text(scanner.statusText).font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal)

            Spacer()

            Button {
                scanner.isScanning ? scanner.stopScan() : scanner.startScan()
            } label: {
                Label(scanner.isScanning ? "stop_scan" : "start_scan",
                      systemImage: scanner.isScanning ? "stop.fill" : "viewfinder")
                    .font(.headline).frame(maxWidth: .infinity).frame(height: 52)
                    .background(scanner.isScanning ? Color.red : Color.cyan, in: RoundedRectangle(cornerRadius: 14))
                    .foregroundStyle(.black)
            }.padding(.horizontal)

            HStack {
                Button("export_ply") {
                    do { shareURL = try scanner.exportPointCloud(); showShare = true }
                    catch { scanner.present(error) }
                }.buttonStyle(.bordered).disabled(scanner.pointCount == 0)
                Button("export_obj") {
                    do { shareURL = try scanner.exportMeshOBJ(); showShare = true }
                    catch { scanner.present(error) }
                }.buttonStyle(.bordered).disabled(scanner.vertexCount == 0)
                Button {
                    scanner.resetScan()
                } label: { Image(systemName: "arrow.counterclockwise") }
                    .buttonStyle(.bordered).disabled(scanner.isScanning)
            }.padding(.bottom, 20)

        }
        .padding(.top, 12)
        .background(Color(red: 0.035, green: 0.045, blue: 0.065).ignoresSafeArea())
        .sheet(isPresented: $showShare) {
            if let shareURL { ShareSheet(items: [shareURL]) }
        }
        .alert("scan_error_title", isPresented: $scanner.showError) {
            Button("common_ok", role: .cancel) {}
        } message: { Text(scanner.errorMessage) }
    }

    private func metric(_ title: LocalizedStringKey, _ value: Int) -> some View {
        VStack(alignment: .leading) {
            Text(value.formatted()).font(.title3.bold())
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
            .padding(10).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }
}
