import Darwin
import Foundation

public enum NetworkAddress {
    /// 같은 Wi-Fi·유선 네트워크의 다른 기기가 이 맥에 접속할 때 쓰는 IPv4 주소 (예: 192.168.0.12).
    /// 연결된 네트워크가 없으면 nil. 여러 개면 en0(보통 Wi-Fi) → en1 … 순으로 고른다.
    public static func localIPv4() -> String? {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return nil }
        defer { freeifaddrs(head) }

        var candidates: [(name: String, address: String)] = []
        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let entry = pointer.pointee
            let flags = Int32(entry.ifa_flags)
            guard let sockaddr = entry.ifa_addr, sockaddr.pointee.sa_family == UInt8(AF_INET),
                  flags & IFF_UP != 0, flags & IFF_RUNNING != 0, flags & IFF_LOOPBACK == 0
            else { continue }

            let name = String(cString: entry.ifa_name)
            // en*: Wi-Fi·유선. utun(VPN)·bridge·awdl 등은 폰에서 접속할 주소가 아니다.
            guard name.hasPrefix("en") else { continue }

            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(sockaddr, socklen_t(sockaddr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0
            else { continue }
            let address = String(cString: host)
            // 169.254.x.x 는 DHCP 실패 시 붙는 자체 할당 주소라 쓸모가 없다
            guard !address.hasPrefix("169.254.") else { continue }
            candidates.append((name, address))
        }

        return candidates.min { lhs, rhs in
            let l = Int(lhs.name.dropFirst(2)) ?? .max
            let r = Int(rhs.name.dropFirst(2)) ?? .max
            return l < r
        }?.address
    }
}
