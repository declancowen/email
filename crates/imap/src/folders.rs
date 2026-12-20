//! The LIST answer as Folders: SPECIAL-USE roles (RFC 6154), common names when the server
//! gives none, and names people can read (modified UTF-7, RFC 3501 5.1.3).

use std::collections::HashMap;

use hyperbox_core::contract::model::FolderRole;
use hyperbox_core::contract::source::RemoteFolder;
use imap_proto::NameAttribute;

use crate::session::Listed;

/// The selectable mailboxes, INBOX first, then in the server's order. `\Noselect` and
/// `\NonExistent` mailboxes hold no mail and are skipped.
pub(crate) fn folders(listed: Vec<Listed>) -> Vec<RemoteFolder> {
    // Role guesses use the original leaf, before the full display path is built. A server
    // with no delimiter can have a literal slash in a folder's name; that is not a parent.
    let common_roles: HashMap<_, _> = listed
        .iter()
        .filter_map(|l| {
            let leaf = match l.delimiter.as_deref().filter(|d| !d.is_empty()) {
                Some(d) => l.path.rsplit(d).next().unwrap_or(&l.path),
                None => &l.path,
            };
            role_by_name(&display_name(leaf, None)).map(|role| (l.path.clone(), role))
        })
        .collect();
    let mut folders = server_folders(listed);
    // Common names give a role only when no mailbox has that role from the server.
    for i in 0..folders.len() {
        if folders[i].role.is_none()
            && let Some(&role) = common_roles.get(&folders[i].remote_id)
            && !folders.iter().any(|f| f.role == Some(role))
        {
            folders[i].role = Some(role);
        }
    }
    folders
}

pub(crate) fn server_folders(listed: Vec<Listed>) -> Vec<RemoteFolder> {
    let mut folders: Vec<RemoteFolder> = listed
        .into_iter()
        .filter(|l| !l.attributes.iter().any(no_mail))
        .map(|l| {
            let special = l.attributes.iter().find_map(special_use);
            let role = special.or_else(|| {
                l.path
                    .eq_ignore_ascii_case("INBOX")
                    .then_some(FolderRole::Inbox)
            });
            let name = display_name(&l.path, l.delimiter.as_deref());
            RemoteFolder {
                remote_id: l.path,
                name,
                role,
            }
        })
        .collect();
    folders.sort_by_key(|f| f.role != Some(FolderRole::Inbox));
    folders
}

fn no_mail(attribute: &NameAttribute<'_>) -> bool {
    match attribute {
        NameAttribute::NoSelect => true,
        NameAttribute::Extension(e) => e.eq_ignore_ascii_case("\\NonExistent"),
        _ => false,
    }
}

fn special_use(attribute: &NameAttribute<'_>) -> Option<FolderRole> {
    Some(match attribute {
        NameAttribute::All => FolderRole::All,
        NameAttribute::Archive => FolderRole::Archive,
        NameAttribute::Drafts => FolderRole::Drafts,
        NameAttribute::Flagged => FolderRole::Starred,
        NameAttribute::Junk => FolderRole::Spam,
        NameAttribute::Sent => FolderRole::Sent,
        NameAttribute::Trash => FolderRole::Trash,
        NameAttribute::Extension(e) if e.eq_ignore_ascii_case("\\Important") => {
            FolderRole::Important
        }
        _ => return None,
    })
}

/// Names that common servers and clients use (Dovecot, Courier, Exchange, Thunderbird).
fn role_by_name(name: &str) -> Option<FolderRole> {
    let name = name.to_lowercase();
    Some(match name.as_str() {
        "sent" | "sent items" | "sent messages" | "sent mail" => FolderRole::Sent,
        "drafts" | "draft" => FolderRole::Drafts,
        "trash" | "deleted items" | "deleted messages" | "bin" => FolderRole::Trash,
        "junk" | "spam" | "junk e-mail" | "junk email" | "bulk mail" => FolderRole::Spam,
        "archive" | "archives" => FolderRole::Archive,
        "all mail" => FolderRole::All,
        "starred" | "flagged" => FolderRole::Starred,
        _ => return None,
    })
}

/// The full decoded path, with the server's hierarchy separator shown as `/`.
/// Split before decoding so a separator in an encoded name stays part of that name.
/// INBOX shows as "Inbox"; the remote id is never changed.
fn display_name(path: &str, delimiter: Option<&str>) -> String {
    if path.eq_ignore_ascii_case("INBOX") {
        return "Inbox".into();
    }
    match delimiter.filter(|d| !d.is_empty()) {
        Some(d) => path
            .split(d)
            .map(|part| decode_utf7(part).unwrap_or_else(|| part.to_owned()))
            .collect::<Vec<_>>()
            .join("/"),
        None => decode_utf7(path).unwrap_or_else(|| path.to_owned()),
    }
}

/// Modified UTF-7: `&` starts base64 of UTF-16BE (with `,` for `/`), `-` ends it, `&-` is `&`.
/// `None` when the text is not valid modified UTF-7.
pub(crate) fn decode_utf7(text: &str) -> Option<String> {
    let mut out = String::new();
    let mut rest = text;
    while let Some(start) = rest.find('&') {
        out.push_str(&rest[..start]);
        let after = &rest[start + 1..];
        let end = after.find('-')?;
        let encoded = &after[..end];
        if encoded.is_empty() {
            out.push('&');
        } else {
            let bytes = decode_base64_unpadded(&encoded.replace(',', "/"))?;
            let (pairs, remainder) = bytes.as_chunks::<2>();
            if !remainder.is_empty() {
                return None;
            }
            let units: Vec<u16> = pairs.iter().copied().map(u16::from_be_bytes).collect();
            out.push_str(&String::from_utf16(&units).ok()?);
        }
        rest = &after[end + 1..];
    }
    out.push_str(rest);
    Some(out)
}

fn decode_base64_unpadded(text: &str) -> Option<Vec<u8>> {
    use base64::Engine;
    use base64::engine::general_purpose::STANDARD_NO_PAD;
    STANDARD_NO_PAD.decode(text).ok()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn listed(path: &str, attributes: Vec<NameAttribute<'static>>) -> Listed {
        Listed {
            path: path.into(),
            delimiter: Some("/".into()),
            attributes,
        }
    }

    #[test]
    fn maps_special_use_then_common_names() {
        let list = vec![
            listed("Archive", vec![]),
            listed("INBOX", vec![]),
            listed("Sent Items", vec![]),
            listed("Mail Sent", vec![NameAttribute::Sent]),
            listed("Trash", vec![]),
            listed("[Gmail]", vec![NameAttribute::NoSelect]),
            listed("Work/Travel", vec![]),
            listed(
                "Junk",
                vec![NameAttribute::Extension("\\HasNoChildren".into())],
            ),
        ];
        let folders = folders(list);
        let roles: Vec<_> = folders
            .iter()
            .map(|f| (f.remote_id.as_str(), f.name.as_str(), f.role))
            .collect();
        assert_eq!(
            roles,
            [
                ("INBOX", "Inbox", Some(FolderRole::Inbox)),
                ("Archive", "Archive", Some(FolderRole::Archive)),
                // The server named "Mail Sent" as \Sent, so "Sent Items" is a plain Folder.
                ("Sent Items", "Sent Items", None),
                ("Mail Sent", "Mail Sent", Some(FolderRole::Sent)),
                ("Trash", "Trash", Some(FolderRole::Trash)),
                ("Work/Travel", "Work/Travel", None),
                ("Junk", "Junk", Some(FolderRole::Spam)),
            ]
        );
    }

    #[test]
    fn full_paths_keep_root_and_nested_labels_distinct() {
        let folders = server_folders(vec![
            listed("DevOps", vec![]),
            listed("Input/DevOps", vec![]),
            listed("Finance", vec![]),
            listed("Input/Finance", vec![]),
            listed("Entw&APw-rfe/&ZeVnLIqe-", vec![]),
        ]);
        let names: Vec<_> = folders
            .iter()
            .map(|f| (f.remote_id.as_str(), f.name.as_str()))
            .collect();
        assert_eq!(
            names,
            [
                ("DevOps", "DevOps"),
                ("Input/DevOps", "Input/DevOps"),
                ("Finance", "Finance"),
                ("Input/Finance", "Input/Finance"),
                ("Entw&APw-rfe/&ZeVnLIqe-", "Entwürfe/日本語"),
            ]
        );
    }

    #[test]
    fn display_paths_use_only_the_servers_hierarchy_separator() {
        for (path, delimiter, expected) in [
            ("Input.Finance", Some("."), "Input/Finance"),
            ("Input/Finance", None, "Input/Finance"),
            ("Input.Finance", None, "Input.Finance"),
            ("Input.Finance", Some(""), "Input.Finance"),
            ("Input/&AP", Some("/"), "Input/&AP"),
            ("INBOX", Some("."), "Inbox"),
        ] {
            assert_eq!(display_name(path, delimiter), expected, "{path}");
        }
    }

    #[test]
    fn fallback_roles_still_use_the_original_leaf() {
        let mut sent = listed("INBOX.Sent", vec![]);
        sent.delimiter = Some(".".into());
        let mut literal = listed("Work/Trash", vec![]);
        literal.delimiter = None;
        let mut empty = listed("Work/Archive", vec![]);
        empty.delimiter = Some("".into());
        let got = folders(vec![sent, listed("Work/Drafts", vec![]), literal, empty]);
        assert_eq!(got[0].name, "INBOX/Sent");
        assert_eq!(got[0].remote_id, "INBOX.Sent");
        assert_eq!(got[0].role, Some(FolderRole::Sent));
        assert_eq!(got[1].role, Some(FolderRole::Drafts));
        assert_eq!(got[2].role, None);
        assert_eq!(got[3].role, None);
        // A server's explicit SPECIAL-USE role still wins over a common-name guess.
        let got = folders(vec![
            listed("Work/Sent", vec![]),
            listed("Other", vec![NameAttribute::Sent]),
        ]);
        assert_eq!(got[0].role, None);
        assert_eq!(got[1].role, Some(FolderRole::Sent));
    }

    #[test]
    fn survives_garbage_names() {
        for input in crate::fuzz::inputs(b"&-,+/AZaz09 \xc3\xa9", 5000) {
            let _ = decode_utf7(&String::from_utf8_lossy(&input));
        }
    }

    #[test]
    fn decodes_modified_utf7() {
        assert_eq!(decode_utf7("Entw&APw-rfe").as_deref(), Some("Entwürfe"));
        assert_eq!(decode_utf7("&ZeVnLIqe-").as_deref(), Some("日本語"));
        assert_eq!(decode_utf7("Tom &- Jerry").as_deref(), Some("Tom & Jerry"));
        assert_eq!(decode_utf7("bad &AP"), None);
    }
}
