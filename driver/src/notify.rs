// Desktop notifications for mode / speed changes.
//
// Talks directly to the freedesktop notification service
// (org.freedesktop.Notifications) over the session D-Bus using gio, which
// GTK already provides: no extra dependency and no `notify-send` subprocess.
// Works on GNOME, KDE, XFCE, etc. Each notification replaces the previous one
// instead of stacking. Disable with V1060P_NOTIFY=0.

use gtk::gio;
use gtk::glib::{self, ToVariant, Variant};
use std::collections::HashMap;

pub struct Notifier {
    connection: Option<gio::DBusConnection>,
    last_id: u32,
}

impl Notifier {
    pub fn new() -> Self {
        let enabled = std::env::var("V1060P_NOTIFY").map_or(true, |v| v.trim() != "0");
        let connection = if enabled {
            match gio::bus_get_sync(gio::BusType::Session, gio::Cancellable::NONE) {
                Ok(connection) => Some(connection),
                Err(e) => {
                    eprintln!("Desktop notifications disabled (no session bus: {e})");
                    None
                }
            }
        } else {
            None
        };
        Notifier { connection, last_id: 0 }
    }

    pub fn show(&mut self, icon: &str, summary: &str, body: &str) {
        let Some(connection) = &self.connection else {
            return;
        };

        let mut hints: HashMap<String, Variant> = HashMap::new();
        // Show as a banner but don't pile up in the notification list.
        hints.insert("transient".into(), true.to_variant());
        hints.insert("desktop-entry".into(), "gotop-tablet".to_variant());

        let parameters = (
            "Gotop Tablet Driver",   // app_name
            self.last_id,            // replaces_id (0 = new)
            icon,                    // app_icon (icon-theme name)
            summary,
            body,
            Vec::<String>::new(),    // actions
            hints,
            2000i32,                 // expire_timeout (ms)
        )
            .to_variant();

        let reply = connection.call_sync(
            Some("org.freedesktop.Notifications"),
            "/org/freedesktop/Notifications",
            "org.freedesktop.Notifications",
            "Notify",
            Some(&parameters),
            Some(glib::VariantTy::new("(u)").expect("valid variant type")),
            gio::DBusCallFlags::NONE,
            500,
            gio::Cancellable::NONE,
        );

        match reply {
            Ok(reply) => {
                if let Some((id,)) = reply.get::<(u32,)>() {
                    self.last_id = id;
                }
            }
            Err(e) => eprintln!("Notification failed: {e}"),
        }
    }
}
