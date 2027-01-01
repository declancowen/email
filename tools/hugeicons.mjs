#!/usr/bin/env node
// Rewrites the ICONS table of crates/tokens/data/icons.js with Hugeicons (free, stroke, MIT)
// under the kit's icon names, from an installed @hugeicons/core-free-icons package:
//
//     node tools/hugeicons.mjs <node_modules/@hugeicons/core-free-icons>
//
// Then `cargo run -p hyperbox-tokens --bin hyperbox-gen-theme` makes Icons.qml.
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

// Kit name → Hugeicons name (the file name without "Icon").
const MAP = {
  "book-heart": "Book02", "book-marked": "BookBookmark01", "book-open": "BookOpen01",
  "book-user": "BookUser", book: "Book01", bookmark: "Bookmark01", briefcase: "Briefcase01",
  "building-2": "Building03", camera: "Camera01", coffee: "Coffee01", dumbbell: "Dumbbell01",
  "gamepad-2": "GameController01", "graduation-cap": "Mortarboard01", heart: "Favourite",
  house: "Home01", landmark: "Bank", leaf: "Leaf01", library: "Library", music: "MusicNote01",
  notebook: "Notebook", plane: "Airplane01", rocket: "Rocket01", "shopping-bag": "ShoppingBag01",
  user: "User", users: "UserGroup", play: "Play", pause: "Pause", "zoom-in": "ZoomInArea",
  "zoom-out": "ZoomOutArea", volume: "VolumeHigh", fit: "FitToScreen", layers: "Layers01",
  inbox: "Inbox", star: "Star", "star-fill": "Star", send: "Sent", file: "File01",
  folder: "Folder01", settings: "Settings02", archive: "Archive02", trash: "Delete02",
  search: "Search01", pencil: "Edit02", paperclip: "Attachment01", x: "Cancel01", check: "Tick02",
  "chevron-down": "ArrowDown01", "chevron-right": "ArrowRight01", "chevron-left": "ArrowLeft01",
  plus: "PlusSign", mail: "Mail01", globe: "Globe02", clock: "Clock01", sliders: "FilterHorizontal",
  "reply-all": "ReplyAll", reply: "Reply", more: "MoreHorizontal", move: "Folder01",
  command: "Command", "wifi-off": "WifiOff01", alert: "AlertCircle", image: "Image01",
  "mark-unread": "Mail01", external: "ArrowUpRight01", forward: "Forward01", copy: "Copy01",
  shield: "Shield01", lock: "LockKey", code: "SourceCode", download: "Download04", eye: "View",
  droplet: "Droplet", "shield-off": "SecurityBlock", "cloud-upload": "CloudUpload",
  calendar: "Calendar03", "map-pin": "Location01", keyboard: "Keyboard", "mark-read": "MailOpen01",
  "check-square": "CheckmarkSquare02", spam: "AlertCircle", info: "InformationCircle",
  undo: "Undo02", refresh: "Refresh", sidebar: "SidebarLeft01", people: "UserMultiple",
  bot: "Robot01", bell: "Notification02", "bell-off": "NotificationOff02", bold: "TextBold",
  italic: "TextItalic", strike: "TextStrikethrough", underline: "TextUnderline",
  indent: "TextIndentMore", outdent: "TextIndentLess", "clear-format": "RemoveFormatting",
  link: "Link01", video: "Video01", unlink: "LinkOff", list: "ListView",
  "list-ordered": "ListOrdered", quote: "QuoteDown", "square-code": "CodeSquare", type: "TextFont",
  sparkle: "Sparkles",
  // The cowen shell: views, labels and their tones, the list and reader headers.
  tag: "Tag01", "mail-open": "MailOpen01", "mail-edit": "MailEdit01", "arrow-up": "ArrowUp02",
  "arrow-down": "ArrowDown02", "chevrons-left": "ArrowLeftDouble", "chevrons-right": "ArrowRightDouble", grid: "LayoutGrid",
  menu: "Menu01", prohibit: "Unavailable", "calendar-check": "CalendarCheckIn01",
  terminal: "ComputerTerminal01", receipt: "Invoice01", "first-aid": "FirstAidKit",
  package: "Package", bed: "Bed", filter: "FilterHorizontal",
};

const n = (v) => String(+v);
// One SVG element as path data on the 24 px grid.
function toPath(tag, a) {
  if (tag === "path") return a.d;
  if (tag === "circle" || tag === "ellipse") {
    const rx = +(a.rx ?? a.r), ry = +(a.ry ?? a.r), cx = +a.cx, cy = +a.cy;
    return `M${n(cx - rx)} ${n(cy)}a${n(rx)} ${n(ry)} 0 1 0 ${n(2 * rx)} 0a${n(rx)} ${n(ry)} 0 1 0 ${n(-2 * rx)} 0`;
  }
  if (tag === "line") return `M${n(a.x1)} ${n(a.y1)}L${n(a.x2)} ${n(a.y2)}`;
  if (tag === "polyline" || tag === "polygon")
    return "M" + a.points.trim().replace(/\s+/g, " ") + (tag === "polygon" ? "Z" : "");
  if (tag === "rect") {
    const x = +(a.x ?? 0), y = +(a.y ?? 0), w = +a.width, h = +a.height;
    const r = Math.min(+(a.rx ?? a.ry ?? 0), w / 2, h / 2);
    if (!r) return `M${n(x)} ${n(y)}h${n(w)}v${n(h)}h${n(-w)}Z`;
    return `M${n(x + r)} ${n(y)}h${n(w - 2 * r)}a${n(r)} ${n(r)} 0 0 1 ${n(r)} ${n(r)}v${n(h - 2 * r)}` +
      `a${n(r)} ${n(r)} 0 0 1 ${n(-r)} ${n(r)}h${n(-(w - 2 * r))}a${n(r)} ${n(r)} 0 0 1 ${n(-r)} ${n(-r)}` +
      `v${n(-(h - 2 * r))}a${n(r)} ${n(r)} 0 0 1 ${n(r)} ${n(-r)}Z`;
  }
  throw new Error(`unknown element ${tag}`);
}

const pkg = process.argv[2];
if (!pkg) throw new Error("usage: node tools/hugeicons.mjs <@hugeicons/core-free-icons folder>");
const esm = path.resolve(pkg, "dist", "esm");
const lines = [];
for (const [name, huge] of Object.entries(MAP)) {
  const { default: nodes } = await import(pathToFileURL(path.join(esm, `${huge}Icon.js`)).href);
  const paths = nodes.map(([tag, attrs]) => toPath(tag, attrs));
  lines.push(`  ${JSON.stringify(name).replace(/"/g, "'")}: [${paths.map((p) => `'${p}'`).join(", ")}],`);
}

const file = new URL("../crates/tokens/data/icons.js", import.meta.url);
const src = fs.readFileSync(file, "utf8");
const start = src.indexOf("var ICONS = {");
const end = src.indexOf("\n};", start);
if (start < 0 || end < 0) throw new Error("no ICONS table in icons.js");
fs.writeFileSync(file, src.slice(0, start) + "var ICONS = {\n" + lines.join("\n") + src.slice(end));
console.log(`icons.js: ${lines.length} Hugeicons`);
