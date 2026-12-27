import Foundation
import MultipeerConnectivity

struct FoundTable: Identifiable, Hashable {
    let peer: MCPeerID
    let name: String
    /// The table speaks the same `Wire.version` as this app.
    let compatible: Bool
    var id: MCPeerID { peer }
}

/// Thin wrapper over MultipeerConnectivity. Works over the same Wi-Fi, and also
/// Mac-to-Mac over peer-to-peer Wi-Fi / Bluetooth when there's no shared network.
/// MultipeerConnectivity calls its delegates on background queues; every callback
/// is hopped to the main actor, in order, before it reaches the game.
final class PeerNetwork: NSObject {
    static let serviceType = "naija-whot"

    let peerID: MCPeerID
    let session: MCSession
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?

    var onData: ((Data, MCPeerID) -> Void)?
    var onState: ((MCPeerID, MCSessionState) -> Void)?
    var onFound: ((FoundTable) -> Void)?
    var onLost: ((MCPeerID) -> Void)?
    var onError: ((String) -> Void)?
    var shouldAccept: ((_ player: MCPeerID, _ compatible: Bool) -> Bool)?

    init(displayName: String) {
        var name = String(displayName.prefix(30))
        if name.isEmpty { name = "Player" }
        peerID = MCPeerID(displayName: name)
        session = MCSession(peer: peerID, securityIdentity: nil, encryptionPreference: .required)
        super.init()
        session.delegate = self
    }

    func startAdvertising(tableName: String) {
        let a = MCNearbyServiceAdvertiser(peer: peerID, discoveryInfo: ["table": String(tableName.prefix(60)), "version": Wire.version], serviceType: Self.serviceType)
        a.delegate = self
        a.startAdvertisingPeer()
        advertiser = a
    }

    func stopAdvertising() {
        advertiser?.stopAdvertisingPeer()
        advertiser = nil
    }

    func startBrowsing() {
        let b = MCNearbyServiceBrowser(peer: peerID, serviceType: Self.serviceType)
        b.delegate = self
        b.startBrowsingForPeers()
        browser = b
    }

    func invite(_ peer: MCPeerID) {
        browser?.invitePeer(peer, to: session, withContext: Data(Wire.version.utf8), timeout: 20)
    }

    func send(_ data: Data, to peers: [MCPeerID]) {
        let targets = peers.filter { session.connectedPeers.contains($0) }
        guard !targets.isEmpty else { return }
        try? session.send(data, toPeers: targets, with: .reliable)
    }

    func stop() {
        advertiser?.stopAdvertisingPeer()
        browser?.stopBrowsingForPeers()
        advertiser = nil
        browser = nil
        session.disconnect()
    }
}

extension PeerNetwork: MCSessionDelegate {
    nonisolated func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        onMain { self.onState?(peerID, state) }
    }

    nonisolated func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        onMain { self.onData?(data, peerID) }
    }

    nonisolated func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    nonisolated func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    nonisolated func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

extension PeerNetwork: MCNearbyServiceAdvertiserDelegate {
    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        let compatible = context == Data(Wire.version.utf8)
        onMain {
            let ok = self.shouldAccept?(peerID, compatible) ?? compatible
            invitationHandler(ok, ok ? self.session : nil)
        }
    }

    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {
        onMain { self.onError?("Couldn't open the table on the network: \(error.localizedDescription)") }
    }
}

extension PeerNetwork: MCNearbyServiceBrowserDelegate {
    nonisolated func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        let name = info?["table"] ?? "\(peerID.displayName)'s table"
        let compatible = info?["version"] == Wire.version
        onMain { self.onFound?(FoundTable(peer: peerID, name: name, compatible: compatible)) }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        onMain { self.onLost?(peerID) }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {
        onMain { self.onError?("Couldn't look for tables: \(error.localizedDescription)") }
    }
}

/// Runs `work` on the main actor, keeping the order the network delivered things in.
private nonisolated func onMain(_ work: @escaping @MainActor () -> Void) {
    DispatchQueue.main.async {
        MainActor.assumeIsolated { work() }
    }
}
