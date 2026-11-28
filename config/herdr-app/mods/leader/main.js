// Leader menu (which-key / Spacemacs style). Open with ctrl-a (keys.json: "mod.open:leader").
// Press a key to run its action and close; a key marked ">" opens a sub-menu in place.
// Esc closes, Backspace goes up one level (and closes at the top).
//
// The whole menu is the MENU table below: a level is { title, groups: [{ title, items }] } and
// an item is { key, label, alias?, to?, do? }. `to` names another level, `do(target, api)` runs
// a command. Add a key by adding a line; nothing else needs to change.
//
// Every action acts on the pane/tab/space that was focused when the menu opened (`target`),
// never on "whatever is focused now": the overlay itself holds the keyboard while it is open.
//
// Keys come from on_key_down on the focused menu (the way picker/prompt/confirm take theirs).
// `leader.<key>` commands delivered to nextCommand() are accepted too, so a "mod:leader" section
// in keys.json (or `herdr-app do leader.v`) drives the same menu.

import { View, div } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { agents, focused, run, props, closeOverlay, theme, nextCommand, layout, home } from "herdr";

// Files / Changes side panel, toggled like the tab bar buttons do (mods/tabs).
const findNode = (n, id) => !n ? null : n.id === id ? n : (n.children ?? []).reduce((hit, c) => hit ?? findNode(c, id), null);
const panel = (id) => () => {
  const root = layout(), p = findNode(root, "panel"), body = findNode(root, "panel-body");
  if (p && !p.hidden && body?.active === id) run("layout.hide", { id: "panel" });
  else { run("layout.select", { stack: "panel-body", child: id }); run("layout.show", { id: "panel" }); }
};

// Commands without a `pane` argument act on the focused pane, so put focus back on the captured
// pane first (the menu has the keyboard while it is open).
const refocus = (t) => { if (t.pane) run("pane.focus", { pane: t.pane }); };
const onPane = (t) => (t.pane ? { pane: t.pane } : {});

const split = (direction) => (t) => run("pane.split", { direction, ...onPane(t) });
const go = (direction) => (t) => { refocus(t); run("pane.go", { direction }); };
const swap = (direction) => (t) => run("pane.swap", { direction, ...onPane(t) });
const close = (t) => run("pane.close", onPane(t));
const zoom = (t) => run("pane.zoom", onPane(t));
const cmd = (name, args) => () => run(name, args ?? {});
const digits = (name, what) => [1, 2, 3, 4, 5, 6, 7, 8, 9].map((n) => ({ key: String(n), label: `${what} ${n}`, do: cmd(name, { index: n }) }));

// The first agent that needs you (blocked, else finished), anywhere.
const attention = () => agents().find((a) => a.status === "blocked") ?? agents().find((a) => a.status === "done");

const PANE = {
  split: { title: "Split / close", items: [
    { key: "v", label: "split right", do: split("right") },
    { key: "s", label: "split down", do: split("down") },
    { key: "x", label: "close pane", do: close },
    { key: "z", label: "zoom pane", do: zoom },
  ] },
  go: { title: "Go", items: [
    { key: "h", label: "go left", do: go("left") },
    { key: "j", label: "go down", do: go("down") },
    { key: "k", label: "go up", do: go("up") },
    { key: "l", label: "go right", do: go("right") },
  ] },
  swap: { title: "Swap", items: [
    { key: "H", label: "swap left", do: swap("left") },
    { key: "J", label: "swap down", do: swap("down") },
    { key: "K", label: "swap up", do: swap("up") },
    { key: "L", label: "swap right", do: swap("right") },
  ] },
};

// Tabs and spaces share a shape: one noun, its own commands, the focused one as target.
const manage = (noun, plural) => [
  { title: noun[0].toUpperCase() + noun.slice(1), items: [
    // New spaces start in ~ (like a tmux new-window); new tabs and splits keep the current folder.
    { key: "n", label: `new ${noun}`, do: () => run(`${noun}.new`, noun === "space" ? { folder: home() } : {}) },
    { key: "x", label: `close ${noun}`, do: (t) => run(`${noun}.close`, t[noun] ? { id: t[noun] } : {}) },
    { key: "r", label: `rename ${noun}`, do: (t) => run(`${noun}.rename`, t[noun] ? { id: t[noun] } : {}) },
    { key: "]", label: `next ${noun}`, do: cmd(`${noun}.next`) },
    { key: "[", label: `previous ${noun}`, do: cmd(`${noun}.prev`) },
  ] },
  { title: `Select ${plural}`, items: digits(`${noun}.select`, noun) },
];

const MENU = {
  root: { title: "", groups: [
    { title: "Panes", items: [
      { key: "v", label: "split right", do: split("right") },
      { key: "s", label: "split down", do: split("down") },
      { key: "h", label: "go left", do: go("left") },
      { key: "j", label: "go down", do: go("down") },
      { key: "k", label: "go up", do: go("up") },
      { key: "l", label: "go right", do: go("right") },
      { key: "x", label: "close pane", do: close },
      { key: "z", label: "zoom pane", do: zoom },
    ] },
    { title: "Do", items: [
      { key: "n", label: "new tab", do: () => run("tab.new") },
      { key: "/", alias: ["f"], label: "search in terminal", do: (t) => { refocus(t); run("terminal.search"); } },
      { key: "b", label: "toggle sidebar", do: cmd("layout.toggle", { id: "sidebar" }) },
      { key: "L", label: "switch layout", do: cmd("layout.switch") },
      { key: ".", label: "go to…", do: cmd("mod.open", { name: "picker" }) },
      { key: "e", label: "files", do: panel("files") },
      { key: "g", label: "changes (git)", do: panel("changes") },
      { key: "?", label: "keybinds help", do: cmd("app.help") },
      { key: ":", alias: [";"], label: "command palette", do: cmd("app.palette") },
      { key: ",", label: "settings", do: cmd("app.settings") },
    ] },
    { title: "Menus", items: [
      { key: "w", label: "pane", to: "pane" },
      { key: "t", label: "tab", to: "tab" },
      { key: "SPC", alias: ["S", "p"], label: "space", to: "space" },
      { key: "a", label: "agent", to: "agent" },
      { key: "1-9", alias: ["1", "2", "3", "4", "5", "6", "7", "8", "9"], label: "go to space", do: (t, k) => run("space.select", { index: Number(k) }) },
    ] },
  ] },
  pane: { title: "pane", groups: [PANE.split, PANE.go, PANE.swap] },
  tab: { title: "tab", groups: manage("tab", "tabs") },
  space: { title: "space", groups: manage("space", "spaces") },
  agent: { title: "agent", groups: [
    { title: "Agents", items: [
      { key: "]", label: "next agent", do: cmd("agent.next") },
      { key: "[", label: "previous agent", do: cmd("agent.prev") },
      { key: "n", label: "agent that needs you", do: () => { const a = attention(); if (a) run("agent.focus", { terminal: a.address }); } },
    ] },
    { title: "This terminal", items: [
      { key: "p", label: "pin to agent list", do: (t) => { if (t.terminal) run("terminal.pin", { terminal: t.terminal, pinned: true }); } },
      { key: "u", label: "unpin", do: (t) => { if (t.terminal) run("terminal.pin", { terminal: t.terminal, pinned: false }); } },
      { key: "c", label: "new Claude tab", do: cmd("tab.new", { argv: ["claude"] }) },
    ] },
  ] },
};

const keysOf = (it) => [it.key, ...(it.alias ?? [])];

export default class Leader extends View {
  init(_props, cx) {
    // Captured now, before the menu takes the keyboard: where every action lands.
    const f = focused();
    this.target = { pane: f?.pane ?? null, terminal: f?.terminal ?? null, tab: f?.tab ?? null, space: f?.space ?? null };
    this.path = [];
    this.handle = cx.focus_handle();
    this.handle.focus();
    cx.timer.after(300, () => this.handle.focus());
    cx.spawn(async (cx) => {
      for (;;) {
        const c = await nextCommand();
        if (c === undefined || c === null) return;
        this.press(String(c), cx);
      }
    });
  }

  level() {
    return MENU[this.path[this.path.length - 1] ?? "root"];
  }

  shut() {
    closeOverlay(props().overlay);
  }

  choose(it, cx) {
    if (it.to) {
      this.path.push(it.to);
      cx.notify();
      return;
    }
    this.shut();
    it.do(this.target, this.lastKey);
  }

  // `key` is a typed character or a name ("escape", "backspace").
  press(key, cx) {
    if (key === "escape") return this.shut();
    if (key === "backspace") {
      if (this.path.length) { this.path.pop(); cx.notify(); } else this.shut();
      return;
    }
    const it = this.level().groups.flatMap((g) => g.items).find((i) => keysOf(i).includes(key));
    this.lastKey = key;
    if (it) this.choose(it, cx);
  }

  render() {
    const t = theme();
    const lvl = this.level();
    const keys = this.path.map((p) => (MENU.root.groups.flatMap((g) => g.items).find((i) => i.to === p) ?? { key: p }).key);
    const crumbText = ["C-a", ...keys].join("  >  ");
    const row = (it) => {
      const sub = Boolean(it.to);
      return h_flex().id(`lk-${this.path.join("-")}-${it.key}`).h(22).px(6).gap(8).items_center().rounded(6).cursor_pointer()
        .hover((s) => s.bg(t.hover))
        .on_click((_e, cx) => this.choose(it, cx))
        .child(h_flex().min_w(22).px(4).h(18).flex_none().items_center().justify_center().rounded(5).bg(t.raised).border_1().border_color(t.border)
          .text_size(11).font_semibold().text_color(sub ? t.accent : t.foreground).child(it.key))
        .child(div().flex_1().truncate().text_color(sub ? t.accent : t.foreground).child(it.label))
        .when(sub, (el) => el.child(div().text_color(t.accent).child("›")));
    };
    const column = (g) => v_flex().flex_1().min_w(0).gap(1)
      .child(div().px(6).pb(2).text_size(11).font_semibold().text_color(t.dim).child(g.title))
      .children(g.items.map(row));

    return v_flex()
      .id("leader")
      .track_focus(this.handle)
      .size_full()
      .min_h(0)
      .p(12)
      .gap(8)
      .bg(t.popover)
      .text_size(12.5)
      .on_key_down((e, cx) => {
        const m = e.modifiers;
        if (m.control || m.platform || m.alt) return; // chords (cmd-space again closes it) go to the app
        const k = e.key === "escape" || e.key === "backspace" ? e.key : e.key === "space" || e.key_char === " " ? "SPC" : e.key_char ?? (e.key.length === 1 ? e.key : null);
        if (!k) return;
        this.press(k, cx);
        cx.stop_propagation();
      })
      .child(h_flex().items_center().gap(10)
        .child(div().text_size(13).font_semibold().text_color(t.foreground).child(crumbText))
        .when(this.path.length > 0, (el) => el.child(div().text_size(12).text_color(t.dim).child(lvl.title)))
        .child(div().flex_1())
        .child(div().text_size(11).text_color(t.dim).child("esc close  ·  ⌫ back")))
      .child(h_flex().flex_1().min_h(0).gap(14).items_start().children(lvl.groups.map(column)));
  }
}
