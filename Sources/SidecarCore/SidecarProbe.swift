import AppKit
import CoreWLAN
import Darwin

/// Reads Sidecar's state from the system.
///
/// Sidecar runs over a network connection to the iPad even when it is cabled. The
/// `SidecarDisplayAgent` and `SidecarRelay` processes (running as the logged-in user)
/// hold a TCP connection to the iPad's link-local IPv6 address; the interface that
/// address is scoped to tells USB (`anri*`) from Wi-Fi (`awdl0`).
@MainActor
public enum SidecarProbe {
    public static func current() -> SidecarState {
        LinkClassifier.resolve(
            agentInterfaces: establishedTCPInterfaces(processName: "SidecarDisplayAgent"),
            relayInterfaces: establishedTCPInterfaces(processName: "SidecarRelay"),
            sidecarScreenPresent: NSScreen.screens.contains { $0.localizedName.localizedCaseInsensitiveContains("Sidecar") },
            wifiInterfaces: Set(CWWiFiClient.shared().interfaceNames() ?? [])
        )
    }

    // MARK: - Processes and sockets (libproc)

    static func pids(named name: String) -> [pid_t] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) + 64)
        let got = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        guard got > 0 else { return [] }
        return pids.prefix(Int(got)).filter { pid in
            guard pid > 0 else { return false }
            var buf = [CChar](repeating: 0, count: 256)
            guard proc_name(pid, &buf, UInt32(buf.count)) > 0 else { return false }
            return string(from: buf) == name
        }
    }

    /// Interface names of every established TCP connection the named process holds.
    static func establishedTCPInterfaces(processName: String) -> [String?] {
        pids(named: processName).flatMap(establishedTCPInterfaces(pid:))
    }

    static func establishedTCPInterfaces(pid: pid_t) -> [String?] {
        let bytes = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
        guard bytes > 0 else { return [] }
        let stride = MemoryLayout<proc_fdinfo>.stride
        var fds = [proc_fdinfo](repeating: proc_fdinfo(), count: Int(bytes) / stride + 8)
        let used = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &fds, Int32(fds.count * stride))
        guard used > 0 else { return [] }

        var result: [String?] = []
        for fd in fds.prefix(Int(used) / stride) where fd.proc_fdtype == PROX_FDTYPE_SOCKET {
            var info = socket_fdinfo()
            let size = Int32(MemoryLayout<socket_fdinfo>.size)
            guard proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDSOCKETINFO, &info, size) == size,
                  info.psi.soi_kind == SOCKINFO_TCP
            else { continue }
            let tcp = info.psi.soi_proto.pri_tcp
            guard tcp.tcpsi_state == TSI_S_ESTABLISHED else { continue }
            result.append(interfaceName(for: tcp.tcpsi_ini))
        }
        return result
    }

    /// A NUL-terminated C string buffer as a Swift string.
    static func string(from buffer: [CChar]) -> String {
        String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    // MARK: - Interface lookup

    static func interfaceName(for ini: in_sockinfo) -> String? {
        if ini.insi_vflag & UInt8(INI_IPV6) != 0 {
            var addr = ini.insi_faddr.ina_6
            let bytes = withUnsafeBytes(of: &addr) { Array($0) }
            // Link-local (fe80::/10): the kernel embeds the scope (interface index) in bytes 2-3.
            if bytes[0] == 0xfe, bytes[1] & 0xc0 == 0x80 {
                let scope = UInt32(bytes[2]) << 8 | UInt32(bytes[3])
                if scope != 0, let name = name(forIndex: scope) { return name }
            }
            if ini.insi_v6.in6_ifindex != 0, let name = name(forIndex: UInt32(ini.insi_v6.in6_ifindex)) {
                return name
            }
            return interfaceOnSameSubnet(ipv6: bytes)
        }
        if ini.insi_vflag & UInt8(INI_IPV4) != 0 {
            let a = ini.insi_faddr.ina_46.i46a_addr4.s_addr // network byte order
            return interfaceOnSameSubnet(ipv4: a)
        }
        return nil
    }

    static func name(forIndex index: UInt32) -> String? {
        var buf = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
        guard if_indextoname(index, &buf) != nil else { return nil }
        return string(from: buf)
    }

    /// Fallback for non-link-local peers: the interface whose prefix contains the address.
    static func interfaceOnSameSubnet(ipv4 peer: in_addr_t) -> String? {
        firstInterface { ifa in
            guard let a = ifa.ifa_addr, a.pointee.sa_family == UInt8(AF_INET), let m = ifa.ifa_netmask else { return false }
            let addr = a.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr.s_addr }
            let mask = m.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr.s_addr }
            return mask != 0 && addr & mask == peer & mask
        }
    }

    static func interfaceOnSameSubnet(ipv6 peer: [UInt8]) -> String? {
        firstInterface { ifa in
            guard let a = ifa.ifa_addr, a.pointee.sa_family == UInt8(AF_INET6), let m = ifa.ifa_netmask else { return false }
            var addr = a.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee.sin6_addr }
            var mask = m.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee.sin6_addr }
            let ab = withUnsafeBytes(of: &addr) { Array($0) }
            let mb = withUnsafeBytes(of: &mask) { Array($0) }
            guard mb.contains(where: { $0 != 0 }), ab[0] != 0xfe else { return false }
            return (0..<16).allSatisfy { ab[$0] & mb[$0] == peer[$0] & mb[$0] }
        }
    }

    static func firstInterface(where match: (ifaddrs) -> Bool) -> String? {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return nil }
        defer { freeifaddrs(head) }
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let ifa = cursor {
            if match(ifa.pointee) { return String(cString: ifa.pointee.ifa_name) }
            cursor = ifa.pointee.ifa_next
        }
        return nil
    }
}
