use godot::prelude::*;
use std::{
    collections::BTreeMap,
    net::Ipv4Addr,
    sync::{
        Arc, Mutex,
        atomic::{AtomicU8, Ordering},
    },
};
use steamworks::{
    CallbackHandle, Client, GameRichPresenceJoinRequested, Server, ServerMode, SteamId,
    SteamServerConnectFailure, SteamServersConnected,
    networking_sockets::{ListenSocket, NetConnection},
    networking_types::{
        ListenSocketEvent, NetworkingConnectionState as State, NetworkingIdentity, SendFlags,
    },
};

// Separate from Boxel and other games using the Spacewar development ID.
const PORT: i32 = 28462;
const MAX_GUESTS: usize = 3;

struct Host {
    listen: Option<ListenSocket>,
    state: Arc<AtomicU8>,
    _callbacks: Vec<CallbackHandle>,
    server: Server,
    next_peer: i32,
}

impl Host {
    fn start() -> Result<Self, String> {
        let (server, _) = Server::init(
            Ipv4Addr::UNSPECIFIED,
            0,
            0xffff,
            ServerMode::NoAuthentication,
            "0.1.0",
        )
        .map_err(|err| err.to_string())?;
        let state = Arc::new(AtomicU8::new(0));
        let ok = state.clone();
        let fail = state.clone();
        let callbacks = vec![
            server
                .register_callback(move |_: SteamServersConnected| ok.store(1, Ordering::Release)),
            server.register_callback(move |err: SteamServerConnectFailure| {
                if !err.still_retrying {
                    fail.store(2, Ordering::Release);
                }
            }),
        ];
        server.set_product("wienerwizard");
        server.set_game_description("Wiener Wizard");
        server.set_dedicated_server(false);
        server.log_on_anonymous();
        Ok(Self {
            listen: None,
            state,
            _callbacks: callbacks,
            server,
            next_peer: 2,
        })
    }

    fn service(&mut self, links: &mut BTreeMap<i32, NetConnection>) -> Result<(), &'static str> {
        self.server.run_callbacks();
        match self.state.load(Ordering::Acquire) {
            0 => return Ok(()),
            1 => (),
            _ => return Err("Steam could not sign in the game server."),
        }
        if self.listen.is_none() {
            self.listen = Some(
                self.server
                    .networking_sockets()
                    .create_listen_socket_p2p(PORT, [])
                    .map_err(|_| "Steam refused the host socket.")?,
            );
        }
        let socket = self.listen.as_ref().unwrap();
        while let Some(event) = socket.try_receive_event() {
            match event {
                ListenSocketEvent::Connecting(request) => {
                    if links.len() < MAX_GUESTS && request.remote().steam_id().is_some() {
                        let _ = request.accept();
                    }
                }
                ListenSocketEvent::Connected(peer) => {
                    if links.len() < MAX_GUESTS && peer.remote().steam_id().is_some() {
                        links.insert(self.next_peer, peer.take_connection());
                        self.next_peer += 1;
                    }
                }
                ListenSocketEvent::Disconnected(_) => (),
            }
        }
        Ok(())
    }
}

#[derive(GodotClass)]
#[class(base=RefCounted,init)]
pub struct WizardSteam {
    links: BTreeMap<i32, NetConnection>,
    host: Option<Host>,
    requests: Arc<Mutex<String>>,
    callback: Option<CallbackHandle>,
    client: Option<Client>,
    published: bool,
}

#[godot_api]
impl WizardSteam {
    #[cfg(feature = "relay-test")]
    #[func]
    fn test_login(&mut self) -> bool {
        if std::env::var("SteamAppId").as_deref() != Ok("480") {
            return false;
        }
        self.host = Host::start().ok();
        self.host.is_some()
    }

    #[cfg(feature = "relay-test")]
    #[func]
    fn test_connect(&mut self, id: i64) -> bool {
        use steamworks::networking_types::{NetworkingConfigEntry, NetworkingConfigValue};
        let Some(host) = &self.host else {
            return false;
        };
        let remote = NetworkingIdentity::new_steam_id(SteamId::from_raw(id as u64));
        let Ok(conn) = host.server.networking_sockets().connect_p2p(
            remote,
            PORT,
            [NetworkingConfigEntry::new_int32(
                NetworkingConfigValue::P2PTransportICEEnable,
                0,
            )],
        ) else {
            return false;
        };
        self.links.insert(1, conn);
        true
    }

    #[func]
    fn user_name(&self) -> GString {
        let name = self.client.as_ref().map(|client| client.friends().name());
        GString::from(name.unwrap_or_default().as_str())
    }

    #[func]
    fn initialize(&mut self, app_id: u32) -> bool {
        if let Some(client) = &self.client {
            return client.user().logged_on();
        }
        let Ok(client) = Client::init_app(app_id) else {
            return false;
        };
        if !client.user().logged_on() {
            return false;
        }
        client.networking_utils().init_relay_network_access();
        let requests = self.requests.clone();
        *requests.lock().unwrap() = client.apps().launch_command_line();
        self.callback = Some(client.register_callback(
            move |req: GameRichPresenceJoinRequested| {
                *requests.lock().unwrap() = req.connect;
            },
        ));
        self.client = Some(client);
        true
    }

    #[func]
    fn take_request(&mut self) -> GString {
        let mut pending = self.requests.lock().unwrap();
        GString::from(&std::mem::take(&mut *pending))
    }

    #[func]
    fn start_host(&mut self) -> bool {
        self.stop_session();
        if self.client.is_none() {
            return false;
        }
        self.host = Host::start().ok();
        self.host.is_some()
    }

    #[func]
    fn server_id(&self) -> i64 {
        self.host
            .as_ref()
            .filter(|h| h.listen.is_some())
            .map_or(0, |h| h.server.steam_id().raw() as i64)
    }

    #[func]
    fn join_host(&mut self, id: i64) -> bool {
        self.stop_session();
        let Some(client) = &self.client else {
            return false;
        };
        let identity = NetworkingIdentity::new_steam_id(SteamId::from_raw(id as u64));
        match client.networking_sockets().connect_p2p(identity, PORT, []) {
            Ok(conn) => {
                self.links.insert(1, conn);
                true
            }
            Err(_) => false,
        }
    }

    #[func]
    fn pump(&mut self) -> GString {
        if let Some(client) = &self.client {
            client.run_callbacks();
            if !client.user().logged_on() {
                return "Steam disconnected. Sign in and try again.".into();
            }
        }
        if let Some(host) = &mut self.host
            && let Err(err) = host.service(&mut self.links)
        {
            return err.into();
        }
        let joining = self.links.contains_key(&1);
        self.links.retain(|_, conn| {
            matches!(
                conn.info().ok().and_then(|i| i.state().ok()),
                Some(State::Connecting | State::FindingRoute | State::Connected)
            )
        });
        if joining && self.links.is_empty() {
            return "Steam connection closed. Check the code and open seats.".into();
        }
        GString::new()
    }

    #[func]
    fn peers(&self) -> PackedInt32Array {
        self.links.keys().copied().collect()
    }

    #[func]
    fn send_bytes(&self, peer: i32, packet: PackedByteArray, reliable: bool) -> bool {
        let flags = if reliable {
            SendFlags::RELIABLE_NO_NAGLE
        } else {
            SendFlags::UNRELIABLE_NO_NAGLE
        };
        self.links
            .get(&peer)
            .is_some_and(|conn| conn.send_message(packet.as_slice(), flags).is_ok())
    }

    #[func]
    fn receive(&mut self, peer: i32) -> Array<PackedByteArray> {
        let mut packets = Array::new();
        if let Some(conn) = self.links.get_mut(&peer)
            && let Ok(batch) = conn.receive_messages(128)
        {
            for msg in batch {
                if msg.data().len() <= 65536 {
                    packets.push(&PackedByteArray::from(msg.data()));
                }
            }
        }
        packets
    }

    #[func]
    fn kick(&mut self, peer: i32) {
        self.links.remove(&peer);
    }

    #[func]
    fn publish(&mut self, code: GString) {
        if let Some(client) = &self.client {
            if code.is_empty() {
                if self.published {
                    client.friends().clear_rich_presence();
                }
                self.published = false;
            } else {
                self.published = client
                    .friends()
                    .set_rich_presence("connect", Some(&format!("+connect {code}")));
                client
                    .friends()
                    .set_rich_presence("status", Some("Playing Wiener Wizard"));
            }
        }
    }

    #[func]
    fn invite(&self, code: GString) -> bool {
        if let Some(client) = &self.client
            && client.utils().is_overlay_enabled()
        {
            client
                .friends()
                .activate_invite_dialog_connect_string(&format!("+connect {code}"));
            return true;
        }
        false
    }

    #[func]
    fn stop_session(&mut self) {
        self.publish(GString::new());
        self.links.clear();
        self.host = None;
    }
}

impl Drop for WizardSteam {
    fn drop(&mut self) {
        self.stop_session();
    }
}

#[cfg(test)]
fn test_host() -> Host {
    use std::time::{Duration, Instant};
    assert_eq!(std::env::var("SteamAppId").as_deref(), Ok("480"));
    let mut host = Host::start().expect("initialize anonymous server");
    let start = Instant::now();
    let mut links = BTreeMap::new();
    while host.listen.is_none() {
        host.service(&mut links)
            .expect("Steam logon and P2P listen");
        assert!(
            start.elapsed() < Duration::from_secs(32),
            "Steam logon timed out"
        );
        std::thread::sleep(Duration::from_millis(10));
    }
    let id = host.server.steam_id().raw();
    assert_eq!(id >> 52, 0x14, "expected a public anonymous game server ID");
    host
}

#[test]
#[ignore = "Needs Valve's server runtime and SteamAppId=480 SteamGameId=480"]
fn anonymous_server() {
    let _host = test_host();
}

#[test]
#[ignore = "Uses two anonymous game servers on the live Steam test app"]
fn relay_round_trip() {
    use std::time::{Duration, Instant};
    use steamworks::networking_types::{NetworkingConfigEntry, NetworkingConfigValue};
    let mut host = test_host();
    let mut links = BTreeMap::new();
    let mut child = None;
    if let Ok(remote) = std::env::var("WW_TEST_REMOTE") {
        let identity = NetworkingIdentity::new_steam_id(SteamId::from_raw(remote.parse().unwrap()));
        let socket = host
            .server
            .networking_sockets()
            .connect_p2p(
                identity,
                PORT,
                [NetworkingConfigEntry::new_int32(
                    NetworkingConfigValue::P2PTransportICEEnable,
                    0,
                )],
            )
            .unwrap();
        links.insert(1, socket);
    } else {
        child = Some(
            std::process::Command::new(std::env::current_exe().unwrap())
                .args(["relay_round_trip", "--ignored"])
                .env("WW_TEST_REMOTE", host.server.steam_id().raw().to_string())
                .spawn()
                .unwrap(),
        );
    }
    let start = Instant::now();
    let mut sent = false;
    loop {
        host.service(&mut links).unwrap();
        assert!(
            start.elapsed() < Duration::from_secs(30),
            "no relay response"
        );
        if let Some(conn) = links.values_mut().next() {
            let info = conn.info().unwrap();
            match info.state().unwrap() {
                State::Connected => {
                    if child.is_none() && !sent {
                        conn.send_message(b"wizard ping", SendFlags::RELIABLE_NO_NAGLE)
                            .unwrap();
                        sent = true;
                    }
                    if let Some(packet) = conn.receive_messages(1).unwrap().first() {
                        if let Some(mut guest) = child {
                            assert_eq!(packet.data(), b"wizard ping");
                            conn.send_message(b"wizard pong", SendFlags::RELIABLE_NO_NAGLE)
                                .unwrap();
                            assert!(guest.wait().unwrap().success());
                        } else {
                            assert_eq!(packet.data(), b"wizard pong");
                        }
                        break;
                    }
                }
                State::Connecting | State::FindingRoute => (),
                state => panic!("Steam disconnected: {state:?} {:?}", info.end_reason()),
            }
        }
        std::thread::sleep(Duration::from_millis(10));
    }
}
