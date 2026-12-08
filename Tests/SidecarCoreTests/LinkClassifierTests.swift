import Testing
@testable import SidecarCore

struct LinkClassifierTests {
    let wifi: Set<String> = ["en0"]

    @Test(arguments: [
        ("anri1", SidecarLink.wired),
        ("anpi0", .wired),
        ("en9", .wired),
        ("awdl0", .wireless),
        ("llw0", .wireless),
        ("en0", .wireless),
        ("utun3", .unknown),
    ])
    func classifiesInterface(name: String, expected: SidecarLink) {
        #expect(LinkClassifier.classify(interface: name, wifiInterfaces: wifi) == expected)
    }

    @Test func inactiveWithoutAgentConnectionOrScreen() {
        // SidecarRelay may keep connections outside a session; they alone don't mean active.
        let state = LinkClassifier.resolve(
            agentInterfaces: [], relayInterfaces: ["awdl0"], sidecarScreenPresent: false, wifiInterfaces: wifi)
        #expect(state == .inactive)
    }

    @Test func wiredFromAgentConnection() {
        let state = LinkClassifier.resolve(
            agentInterfaces: ["anri1"], relayInterfaces: ["anri1"], sidecarScreenPresent: true, wifiInterfaces: wifi)
        #expect(state == .active(link: .wired, interface: "anri1"))
    }

    @Test func wirelessFromAgentConnection() {
        let state = LinkClassifier.resolve(
            agentInterfaces: ["awdl0"], relayInterfaces: [], sidecarScreenPresent: false, wifiInterfaces: wifi)
        #expect(state == .active(link: .wireless, interface: "awdl0"))
    }

    @Test func agentConnectionWinsOverRelay() {
        let state = LinkClassifier.resolve(
            agentInterfaces: ["awdl0"], relayInterfaces: ["anri1"], sidecarScreenPresent: true, wifiInterfaces: wifi)
        #expect(state == .active(link: .wireless, interface: "awdl0"))
    }

    @Test func screenWithoutKnownLinkIsUnknown() {
        let state = LinkClassifier.resolve(
            agentInterfaces: [nil], relayInterfaces: [], sidecarScreenPresent: true, wifiInterfaces: wifi)
        #expect(state == .active(link: .unknown, interface: nil))
    }
}
