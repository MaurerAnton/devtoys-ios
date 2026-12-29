// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct WellKnownPort: Equatable, Hashable, Sendable {
    public let number: Int
    public let transport: String
    public let service: String
    public let note: String

    public init(_ number: Int, _ transport: String, _ service: String, _ note: String) {
        self.number = number
        self.transport = transport
        self.service = service
        self.note = note
    }
}

private let tcp = "TCP"
private let udp = "UDP"
private let both = "TCP/UDP"

public let wellKnownPorts: [WellKnownPort] = [
    WellKnownPort(20, tcp, "ftp-data", "FTP data transfer"),
    WellKnownPort(21, tcp, "ftp", "FTP control"),
    WellKnownPort(22, tcp, "ssh", "SSH, SFTP and scp"),
    WellKnownPort(23, tcp, "telnet", "Telnet, unencrypted"),
    WellKnownPort(25, tcp, "smtp", "Mail relay between servers"),
    WellKnownPort(53, both, "dns", "DNS queries"),
    WellKnownPort(67, udp, "dhcp", "DHCP server"),
    WellKnownPort(68, udp, "dhcp", "DHCP client"),
    WellKnownPort(69, udp, "tftp", "Trivial FTP, network boot"),
    WellKnownPort(80, tcp, "http", "HTTP"),
    WellKnownPort(88, both, "kerberos", "Kerberos authentication"),
    WellKnownPort(102, tcp, "s7", "Siemens S7 PLC (ISO-TSAP)"),
    WellKnownPort(110, tcp, "pop3", "POP3 mail"),
    WellKnownPort(111, both, "rpcbind", "ONC RPC port mapper"),
    WellKnownPort(113, tcp, "ident", "Ident protocol"),
    WellKnownPort(119, tcp, "nntp", "Usenet news"),
    WellKnownPort(123, udp, "ntp", "Time synchronization"),
    WellKnownPort(135, tcp, "msrpc", "Microsoft RPC endpoint mapper"),
    WellKnownPort(137, udp, "netbios-ns", "NetBIOS name service"),
    WellKnownPort(138, udp, "netbios-dgm", "NetBIOS datagram service"),
    WellKnownPort(139, tcp, "netbios-ssn", "NetBIOS session, SMB over NetBIOS"),
    WellKnownPort(143, tcp, "imap", "IMAP mail"),
    WellKnownPort(161, udp, "snmp", "SNMP queries"),
    WellKnownPort(162, udp, "snmptrap", "SNMP traps"),
    WellKnownPort(179, tcp, "bgp", "BGP routing"),
    WellKnownPort(389, both, "ldap", "LDAP directory"),
    WellKnownPort(427, both, "slp", "Service Location Protocol"),
    WellKnownPort(443, both, "https", "HTTPS; UDP carries HTTP/3 (QUIC)"),
    WellKnownPort(445, tcp, "smb", "SMB, Windows file sharing"),
    WellKnownPort(465, tcp, "smtps", "Mail submission over implicit TLS"),
    WellKnownPort(500, udp, "isakmp", "IPsec IKE"),
    WellKnownPort(502, tcp, "modbus", "Modbus TCP"),
    WellKnownPort(514, udp, "syslog", "Syslog"),
    WellKnownPort(515, tcp, "lpd", "Line printer daemon"),
    WellKnownPort(520, udp, "rip", "RIP routing"),
    WellKnownPort(546, udp, "dhcpv6-client", "DHCPv6 client"),
    WellKnownPort(547, udp, "dhcpv6-server", "DHCPv6 server"),
    WellKnownPort(548, tcp, "afp", "Apple Filing Protocol"),
    WellKnownPort(554, both, "rtsp", "RTSP streaming, IP cameras"),
    WellKnownPort(587, tcp, "submission", "Mail submission with STARTTLS"),
    WellKnownPort(631, both, "ipp", "Internet Printing Protocol, CUPS"),
    WellKnownPort(636, tcp, "ldaps", "LDAP over TLS"),
    WellKnownPort(853, both, "domain-s", "DNS over TLS / QUIC"),
    WellKnownPort(873, tcp, "rsync", "rsync daemon"),
    WellKnownPort(989, tcp, "ftps-data", "FTP data over TLS"),
    WellKnownPort(990, tcp, "ftps", "FTP control over TLS"),
    WellKnownPort(993, tcp, "imaps", "IMAP over TLS"),
    WellKnownPort(995, tcp, "pop3s", "POP3 over TLS"),
    WellKnownPort(1080, tcp, "socks", "SOCKS proxy"),
    WellKnownPort(1099, tcp, "rmiregistry", "Java RMI registry"),
    WellKnownPort(1194, udp, "openvpn", "OpenVPN"),
    WellKnownPort(1433, tcp, "mssql", "Microsoft SQL Server"),
    WellKnownPort(1434, udp, "mssql-browser", "SQL Server Browser"),
    WellKnownPort(1521, tcp, "oracle", "Oracle database listener"),
    WellKnownPort(1701, udp, "l2tp", "L2TP VPN"),
    WellKnownPort(1723, tcp, "pptp", "PPTP VPN"),
    WellKnownPort(1812, udp, "radius", "RADIUS authentication"),
    WellKnownPort(1813, udp, "radius-acct", "RADIUS accounting"),
    WellKnownPort(1883, tcp, "mqtt", "MQTT"),
    WellKnownPort(1900, udp, "ssdp", "SSDP / UPnP discovery"),
    WellKnownPort(1935, tcp, "rtmp", "RTMP streaming"),
    WellKnownPort(2049, both, "nfs", "Network File System"),
    WellKnownPort(2181, tcp, "zookeeper", "ZooKeeper client"),
    WellKnownPort(2222, tcp, "ssh-alt", "Common alternate SSH port"),
    WellKnownPort(2375, tcp, "docker", "Docker API without TLS. Never expose it"),
    WellKnownPort(2376, tcp, "docker-tls", "Docker API over TLS"),
    WellKnownPort(2377, tcp, "swarm", "Docker Swarm cluster management"),
    WellKnownPort(2379, tcp, "etcd", "etcd client API"),
    WellKnownPort(2380, tcp, "etcd-peer", "etcd peer traffic"),
    WellKnownPort(3000, tcp, "dev-server", "Grafana; Node.js and Rails dev servers"),
    WellKnownPort(3100, tcp, "loki", "Grafana Loki"),
    WellKnownPort(3128, tcp, "squid", "Squid HTTP proxy"),
    WellKnownPort(3260, tcp, "iscsi", "iSCSI storage"),
    WellKnownPort(3268, tcp, "globalcatalog", "Active Directory Global Catalog"),
    WellKnownPort(3306, tcp, "mysql", "MySQL and MariaDB"),
    WellKnownPort(3389, both, "rdp", "Remote Desktop"),
    WellKnownPort(3478, both, "stun", "STUN / TURN for WebRTC"),
    WellKnownPort(3690, tcp, "svn", "Subversion"),
    WellKnownPort(4040, tcp, "spark-ui", "Spark application UI"),
    WellKnownPort(4200, tcp, "angular", "Angular dev server"),
    WellKnownPort(4222, tcp, "nats", "NATS messaging"),
    WellKnownPort(4317, tcp, "otlp-grpc", "OpenTelemetry OTLP over gRPC"),
    WellKnownPort(4318, tcp, "otlp-http", "OpenTelemetry OTLP over HTTP"),
    WellKnownPort(4369, tcp, "epmd", "Erlang port mapper, RabbitMQ"),
    WellKnownPort(4500, udp, "ipsec-nat-t", "IPsec NAT traversal"),
    WellKnownPort(4789, udp, "vxlan", "VXLAN overlay networks"),
    WellKnownPort(4840, tcp, "opc-ua", "OPC UA industrial automation"),
    WellKnownPort(5000, tcp, "dev-server", "Flask dev server, Docker registry, macOS AirPlay"),
    WellKnownPort(5005, tcp, "jdwp", "Common Java debugger (JDWP) port"),
    WellKnownPort(5037, tcp, "adb-server", "ADB server on the computer"),
    WellKnownPort(5044, tcp, "beats", "Logstash Beats input"),
    WellKnownPort(5060, both, "sip", "SIP VoIP signaling"),
    WellKnownPort(5061, tcp, "sips", "SIP over TLS"),
    WellKnownPort(5173, tcp, "vite", "Vite dev server"),
    WellKnownPort(5222, tcp, "xmpp", "XMPP client connections"),
    WellKnownPort(5228, tcp, "fcm", "Google Play services and Firebase Cloud Messaging"),
    WellKnownPort(5353, udp, "mdns", "Multicast DNS, Bonjour"),
    WellKnownPort(5432, tcp, "postgresql", "PostgreSQL"),
    WellKnownPort(5554, tcp, "emulator-console", "Android emulator console"),
    WellKnownPort(5555, tcp, "adb", "ADB over TCP/IP on the device"),
    WellKnownPort(5601, tcp, "kibana", "Kibana"),
    WellKnownPort(5672, tcp, "amqp", "AMQP, RabbitMQ"),
    WellKnownPort(5683, udp, "coap", "CoAP for IoT"),
    WellKnownPort(5900, tcp, "vnc", "VNC, display :0"),
    WellKnownPort(5938, tcp, "teamviewer", "TeamViewer"),
    WellKnownPort(5984, tcp, "couchdb", "CouchDB"),
    WellKnownPort(5985, tcp, "winrm", "Windows Remote Management over HTTP"),
    WellKnownPort(5986, tcp, "winrm-https", "Windows Remote Management over HTTPS"),
    WellKnownPort(6000, tcp, "x11", "X11, display :0"),
    WellKnownPort(6006, tcp, "tensorboard", "TensorBoard, Storybook"),
    WellKnownPort(6379, tcp, "redis", "Redis"),
    WellKnownPort(6443, tcp, "kube-apiserver", "Kubernetes API server"),
    WellKnownPort(6667, tcp, "irc", "IRC"),
    WellKnownPort(6881, both, "bittorrent", "BitTorrent"),
    WellKnownPort(7000, tcp, "cassandra", "Cassandra inter-node traffic"),
    WellKnownPort(7077, tcp, "spark", "Spark standalone master"),
    WellKnownPort(7474, tcp, "neo4j", "Neo4j browser"),
    WellKnownPort(7687, tcp, "bolt", "Neo4j Bolt protocol"),
    WellKnownPort(7946, both, "gossip", "Docker Swarm and Serf node discovery"),
    WellKnownPort(8000, tcp, "http-alt", "Django and Python http.server"),
    WellKnownPort(8009, tcp, "ajp", "Tomcat AJP connector"),
    WellKnownPort(8080, tcp, "http-alt", "Alternate HTTP, Tomcat, proxies"),
    WellKnownPort(8081, tcp, "metro", "React Native Metro bundler, alternate HTTP"),
    WellKnownPort(8086, tcp, "influxdb", "InfluxDB HTTP API"),
    WellKnownPort(8088, tcp, "yarn", "Hadoop YARN resource manager UI"),
    WellKnownPort(8096, tcp, "jellyfin", "Jellyfin media server"),
    WellKnownPort(8125, udp, "statsd", "StatsD metrics"),
    WellKnownPort(8161, tcp, "activemq-web", "ActiveMQ web console"),
    WellKnownPort(8200, tcp, "vault", "HashiCorp Vault"),
    WellKnownPort(8384, tcp, "syncthing-gui", "Syncthing web GUI"),
    WellKnownPort(8443, tcp, "https-alt", "Alternate HTTPS"),
    WellKnownPort(8472, udp, "flannel", "Flannel VXLAN backend"),
    WellKnownPort(8500, tcp, "consul", "Consul HTTP API"),
    WellKnownPort(8761, tcp, "eureka", "Spring Cloud Eureka"),
    WellKnownPort(8883, tcp, "mqtts", "MQTT over TLS"),
    WellKnownPort(8888, tcp, "jupyter", "Jupyter Notebook"),
    WellKnownPort(9000, tcp, "php-fpm", "PHP-FPM, SonarQube, MinIO API"),
    WellKnownPort(9042, tcp, "cql", "Cassandra CQL clients"),
    WellKnownPort(9090, tcp, "prometheus", "Prometheus"),
    WellKnownPort(9092, tcp, "kafka", "Kafka broker"),
    WellKnownPort(9093, tcp, "alertmanager", "Prometheus Alertmanager"),
    WellKnownPort(9100, tcp, "node-exporter", "Prometheus node exporter, raw printing"),
    WellKnownPort(9200, tcp, "elasticsearch", "Elasticsearch HTTP API"),
    WellKnownPort(9222, tcp, "devtools", "Chrome remote debugging"),
    WellKnownPort(9229, tcp, "node-inspect", "Node.js inspector"),
    WellKnownPort(9300, tcp, "es-transport", "Elasticsearch node transport"),
    WellKnownPort(9411, tcp, "zipkin", "Zipkin tracing"),
    WellKnownPort(9418, tcp, "git", "Git protocol"),
    WellKnownPort(9870, tcp, "hdfs-ui", "HDFS NameNode web UI"),
    WellKnownPort(9993, udp, "zerotier", "ZeroTier"),
    WellKnownPort(10250, tcp, "kubelet", "Kubelet API"),
    WellKnownPort(11211, both, "memcached", "Memcached"),
    WellKnownPort(15672, tcp, "rabbitmq-ui", "RabbitMQ management UI"),
    WellKnownPort(16686, tcp, "jaeger-ui", "Jaeger tracing UI"),
    WellKnownPort(19132, udp, "minecraft-be", "Minecraft Bedrock server"),
    WellKnownPort(20000, tcp, "dnp3", "DNP3 SCADA"),
    WellKnownPort(22000, both, "syncthing", "Syncthing file sync"),
    WellKnownPort(24224, tcp, "fluentd", "Fluentd forward input"),
    WellKnownPort(25565, tcp, "minecraft", "Minecraft Java server"),
    WellKnownPort(27017, tcp, "mongodb", "MongoDB"),
    WellKnownPort(32400, tcp, "plex", "Plex Media Server"),
    WellKnownPort(41641, udp, "tailscale", "Tailscale WireGuard traffic"),
    WellKnownPort(44818, tcp, "ethernet-ip", "EtherNet/IP industrial protocol"),
    WellKnownPort(47808, udp, "bacnet", "BACnet building automation"),
    WellKnownPort(50051, tcp, "grpc", "Common gRPC example port"),
    WellKnownPort(51820, udp, "wireguard", "WireGuard default"),
    WellKnownPort(61616, tcp, "activemq", "ActiveMQ OpenWire")
]

public func filterPorts(_ query: String) -> [WellKnownPort] {
    let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
    if q.isEmpty { return wellKnownPorts }
    let lower = q.lowercased()
    return wellKnownPorts.filter {
        String($0.number).hasPrefix(q) ||
            $0.service.lowercased().contains(lower) ||
            $0.note.lowercased().contains(lower) ||
            $0.transport.lowercased().contains(lower)
    }
}

private let listedPortSet: Set<Int> = Set(wellKnownPorts.map { $0.number })

public func randomFreePort(rng: inout SystemRandomNumberGenerator) -> Int {
    while true {
        let port = 49152 + Int(rng.next() % UInt64(65536 - 49152))
        if !listedPortSet.contains(port) { return port }
    }
}

public func portRangeLabel(_ port: Int) -> String {
    if port < 1024 { return "System ports (0-1023)" }
    if port < 49152 { return "Registered ports (1024-49151)" }
    return "Dynamic ports (49152-65535)"
}

public final class PortReferenceTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "port-reference",
        title: "Well-Known Ports",
        description: "Look up common TCP and UDP port numbers",
        sfSymbol: "network",
        category: .networkSystem,
        keywords: ["port", "ports", "tcp", "udp", "service", "firewall", "random port"]
    )
    public init() {}
}
