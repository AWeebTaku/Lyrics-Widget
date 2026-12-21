// Checks for plasmoid/contents/ui/card/layouts.js. Run: node tests/layouts.test.js
const fs = require("fs");
const src = fs.readFileSync(__dirname + "/../plasmoid/contents/ui/card/layouts.js", "utf8").replace(".pragma library", "");
const L = new Function(src + ";return {modes, layout, luminance, naturalSize, needsResize, minSize, sizeText, partsFor, setEdit, getEdit, resetEdits, editsFor, vizBase, baseRect}")();
let failures = 0;
function check(c, msg) { if (!c) { ++failures; console.log("FAIL", msg); } }
const inside = (r, W, H) => !r || (r.x >= 0 && r.y >= 0 && r.w >= 0 && r.h >= 0 && r.x + r.w <= W && r.y + r.h <= H);
const overlap = (a, b) => a && b && a.w > 0 && a.h > 0 && b.w > 0 && b.h > 0 && a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;

check(L.modes.length === 12 && L.modes.every((m, i) => m.id === i), "modes are numbered 0..11");
check(L.modes.every(m => L.naturalSize(m.id).length === 2 && L.naturalSize(m.id)[0] > 0), "every layout has a natural size");
// lyrics only is today's widget: lyrics fill everything, no card parts
const l0 = L.layout(0, 480, 200, 96);
check(l0.lyrics.w === 480 && l0.lyrics.h === 200 && !l0.art && !l0.info && !l0.controls && !l0.progress, "mode 0 untouched");
check(L.layout(1, 480, 200, 96).vizFill && L.layout(1, 480, 200, 96).lyrics === null, "visualizer only");
// every part stays inside the widget, and the main parts do not sit on top of each other, for a range of sizes
for (const [W, H] of [[360, 160], [480, 200], [640, 260], [420, 380], [300, 120], [800, 90]]) {
    for (const m of L.modes) {
        const o = L.layout(m.id, W, H, 96);
        for (const k of ["art", "info", "controls", "progress", "lyrics", "clock", "vizRect"])
            check(inside(o[k], W, H), `mode ${m.id} ${W}x${H}: ${k} inside`);
        if (m.id === 2 || m.id === 3 || m.id === 6 || m.id === 10) {
            for (const [a, b] of [["info", "controls"], ["info", "progress"], ["controls", "progress"], ["art", "info"], ["art", "controls"], ["lyrics", "progress"], ["lyrics", "controls"]])
                if (H >= 200 && W >= 360) check(!overlap(o[a], o[b]), `mode ${m.id} ${W}x${H}: ${a} and ${b} do not overlap`);
        }
    }
}
// art never exceeds the setting or the widget
check(L.layout(2, 480, 200, 400).art.w <= 200 - 28, "art is capped by the height");
check(L.layout(2, 480, 200, 20).art.w === 32, "art has a minimum");
// orbit has a ring rect that contains the art
const o7 = L.layout(7, 400, 400, 96);
check(o7.orbit && o7.vizRect && o7.art.x >= o7.vizRect.x && o7.art.x + o7.art.w <= o7.vizRect.x + o7.vizRect.w, "orbit art sits inside the ring");
// luminance: light and dark colours, Qt's alpha-first form, and not-a-colour
check(L.luminance("#ffffff").lum > 0.99 && L.luminance("#000000").lum < 0.01 && L.luminance("#ffffff").alpha === 1, "luminance of white and black");
const lt = L.luminance("#80f0f0f0");
check(Math.abs(lt.alpha - 128 / 255) < 1e-6 && lt.lum > 0.8, "alpha comes first in #aarrggbb");
check(L.luminance("#cc1c2030").lum < 0.05 && L.luminance("red") === null && L.luminance("") === null, "dark colour and bad input");
// at its natural size every layout fits and shows what it should
for (const m of L.modes) {
    const [nw, nh] = L.naturalSize(m.id), o = L.layout(m.id, nw, nh, 96);
    for (const k of ["art", "info", "controls", "progress", "lyrics", "clock", "vizRect"]) check(inside(o[k], nw, nh), `mode ${m.id} natural size: ${k} inside`);
    if (m.id >= 2 && m.id !== 1 && m.id !== 8 && m.id !== 11) check(o.info || o.art, `mode ${m.id} shows something at its natural size`);
}
// the icon is only the cover with a ring; the poster honours its options
const ic = L.layout(11, 64, 64, 96);
check(ic.ring && ic.art && ic.art.w >= 48 && !ic.info && !ic.controls && ic.lyrics === null, "icon layout");
check(L.layout(8, 440, 220, 96, 14, { posterClock: false }).clock === null && L.layout(8, 440, 220, 96, 14, { posterLines: 1 }).info.h < L.layout(8, 440, 220, 96, 14, { posterLines: 2 }).info.h, "poster options");
// orbit with the title inside: the cover is smaller and sits above the title
const oa = L.layout(7, 340, 380, 96), ob = L.layout(7, 340, 380, 96, 14, { orbitCenter: 1 });
check(ob.art.w < oa.art.w && ob.art.y < oa.art.y, "orbit with the title in the middle makes room for it");
// hover buttons and the sync row: placed by the layout, inside the card, and clear of the card's own buttons and seek bar
for (const m of L.modes.filter(m => m.id >= 2 && m.id !== 11)) {
    const [W, H] = L.naturalSize(m.id);
    const o = L.layout(m.id, W, H, 96, 14, {});
    if (!o.tools) continue;
    check(inside(o.tools, W, H) && inside(o.nudge, W, H), `${m.name}: hover buttons and sync row inside the card`);
    check(!overlap(o.tools, o.controls) && !overlap(o.tools, o.progress), `${m.name}: hover buttons clear of the card's buttons and seek bar`);
    check(!overlap(o.nudge, o.progress), `${m.name}: sync row clear of the seek bar`);
}
check(L.layout(11, 64, 64, 96, 14, {}).tools === null, "icon layout has no lyric hover buttons");
// which arrangements need a resize
check(!L.needsResize(0, 100, 50) && !L.needsResize(1, 100, 50), "lyrics only and visualizer only never need a resize");
check(L.needsResize(8, 760, 100) && L.needsResize(7, 760, 100), "poster and orbit need more than a 100 px high widget");
check(!L.needsResize(9, 760, 100) && !L.needsResize(4, 760, 100), "slim strip and inline fit a 100 px high widget");
check(!L.needsResize(8, 0, 0), "a free widget is never too small");

// ---- editing a layout: hide, move, resize, see-through, per layout
{
    const base = L.layout(2, 420, 160, 96, 14, {});
    let e = L.setEdit("{}", 2, "art", "dx", 30);
    e = L.setEdit(e, 2, "art", "dw", -20);
    e = L.setEdit(e, 2, "controls", "show", false);
    e = L.setEdit(e, 2, "info", "opacity", 50);
    e = L.setEdit(e, 2, "info", "size", 22);
    const o = L.layout(2, 420, 160, 96, 14, { edits: e });
    check(o.art.x === base.art.x + 30 && o.art.w === base.art.w - 20 && o.art.y === base.art.y, "an edit moves and resizes a part by the difference");
    check(o.controls === null && o.hidden.controls === true, "an edit can hide a part");
    check(o.opacity.info === 0.5 && o.infoSize === 22, "opacity and the title size are edits");
    check(JSON.stringify(o.progress) === JSON.stringify(base.progress), "parts without an edit are untouched");
    // the same edits follow the card when it is resized, and other layouts are not affected
    const big = L.layout(2, 840, 320, 96, 14, { edits: e }), bigBase = L.layout(2, 840, 320, 96, 14, {});
    const nat = L.naturalSize(2);
    const natBase = L.layout(2, nat[0], nat[1], 96, 14, {}).art;
    check(Math.abs(big.art.x - (natBase.x + 30) / nat[0] * 840) <= 1 && big.art.y === bigBase.art.y, "an older edit keeps the share the settings showed, and leaves what it did not touch");
    check(JSON.stringify(L.layout(3, 420, 160, 96, 14, { edits: e }).art) === JSON.stringify(L.layout(3, 420, 160, 96, 14, {}).art), "edits of one layout do not touch another");
    // a size never goes below 8 px
    check(L.layout(2, 420, 160, 96, 14, { edits: L.setEdit("{}", 2, "art", "dw", -500) }).art.w === 8, "a part cannot be made smaller than 8 px");
    // the background is a part of the card: whole widget by default, editable
    check(JSON.stringify(base.backdrop) === JSON.stringify({ x: 0, y: 0, w: 420, h: 160 }) && base.surface === null, "the widget's background covers it all; the card panel is off until turned on");
    // margin and padding: both keep the content away from the box edges, margin first; box-only parts have no padding
    {
        const b0 = L.layout(2, 420, 160, 96, 14, {}).info;
        let m = L.setEdit("{}", 2, "info", "ml", 10); m = L.setEdit(m, 2, "info", "mt", 4);
        const a = L.layout(2, 420, 160, 96, 14, { edits: m }).info;
        check(a.x === b0.x + 10 && a.y === b0.y + 4 && a.w === b0.w - 10 && a.h === b0.h - 4, "a margin shrinks the part's box from its sides");
        const pd = L.layout(2, 420, 160, 96, 14, { edits: L.setEdit(m, 2, "info", "pl", 6) }).info;
        check(pd.x === a.x + 6 && pd.w === a.w - 6, "padding comes on top of the margin");
        const nat = L.naturalSize(2), big = L.layout(2, 840, 320, 96, 14, { edits: m }).info, bigBase = L.layout(2, 840, 320, 96, 14, {}).info;
        check(Math.abs(big.x - (bigBase.x + 10 * 840 / nat[0])) <= 1, "spacing keeps its share when the widget is resized");
        const vz = L.setEdit(L.setEdit("{}", 2, "viz", "pl", 9), 2, "viz", "ml", 5);
        check(L.layout(2, 420, 160, 96, 14, { edits: vz }).vizPlace.x === L.layout(2, 420, 160, 96, 14, {}).vizPlace.x + 5, "the visualizer takes a margin but no padding");
    }
    {
        let big = L.setEdit("{}", 2, "info", "dx", 900); big = L.setEdit(big, 2, "info", "dw", 900); big = L.setEdit(big, 2, "controls", "dy", -500);
        const o2 = L.layout(2, 420, 160, 96, 14, { edits: big });
        check(o2.info.x >= 0 && o2.info.x + o2.info.w <= 420 && o2.controls.y >= 0 && o2.controls.y + o2.controls.h <= 160, "an edited part never reaches past the widget");
    }
    // a place set as a share of the widget is exactly that share at any widget size (0 included)
    for (const [w, h] of [[340, 110], [1360, 150], [420, 400]]) {
        let f = L.setEdit("{}", 10, "viz", "fx", 0); f = L.setEdit(f, 10, "viz", "fy", 0); f = L.setEdit(f, 10, "viz", "fw", 1); f = L.setEdit(f, 10, "viz", "fh", 1);
        const v = L.layout(10, w, h, 96, 14, { edits: f }).vizPlace;
        check(v.x === 0 && v.y === 0 && v.w === w && v.h === h, `a part set to 0, 0, 100 %, 100 % covers the widget at ${w} x ${h}`);
    }
    // Width and Height are a share of what is left to the edge: 100 % always reaches it
    {
        let f = L.setEdit("{}", 10, "viz", "fx", 0.25); f = L.setEdit(f, 10, "viz", "fy", 0.5); f = L.setEdit(f, 10, "viz", "fw", 1); f = L.setEdit(f, 10, "viz", "fh", 1);
        const v = L.layout(10, 1360, 150, 96, 14, { edits: f }).vizPlace;
        check(v.x === 340 && v.x + v.w === 1360 && v.y === 75 && v.y + v.h === 150, "100 % width and height reach the right and bottom edges from X and Y");
        const half = L.layout(10, 1000, 100, 96, 14, { edits: L.setEdit(L.setEdit("{}", 10, "viz", "fx", 0.5), 10, "viz", "fw", 0.5) }).vizPlace;
        check(half.x === 500 && half.w === 250, "50 % is half of what is left");
    }
    // an edit that leaves a part no room (X at 100 %, width 0) cannot collapse it
    {
        let bad = L.setEdit("{}", 10, "tools", "show", true); for (const [k, v] of [["fx", 1], ["fy", 0], ["fh", 1], ["fw", 0]]) bad = L.setEdit(bad, 10, "tools", k, v);
        const t = L.layout(10, 1360, 150, 96, 14, { edits: bad }).tools;
        check(t && t.w >= 26 && t.h > 0 && t.x + t.w <= 1360, "a part set to X 100 % and width 0 keeps a usable size");
        let c = L.setEdit("{}", 10, "controls", "fx", 1); c = L.setEdit(c, 10, "controls", "fw", 1);
        const cc = L.layout(10, 1360, 150, 96, 14, { edits: c }).controls;
        check(cc && cc.w >= 26 && cc.x + cc.w <= 1360, "a part at X 100 % and width 100 % does not collapse");
    }
    // a part the layout drops on a small widget (the sync row) stays where the user put it
    {
        let n = L.setEdit("{}", 10, "nudge", "fx", 0); n = L.setEdit(n, 10, "nudge", "fy", 0.8); n = L.setEdit(n, 10, "nudge", "fw", 1); n = L.setEdit(n, 10, "nudge", "fh", 0.2);
        for (const h of [80, 100, 150, 400]) {
            const q = L.layout(10, 1360, h, 96, 14, { edits: n }).nudge;
            check(q && Math.abs(q.y - 0.8 * h) <= 1 && q.x === 0, `a placed sync row is there at height ${h}`);
        }
    }
    const panelOn = L.setEdit("{}", 2, "surface", "show", true);
    check(JSON.stringify(L.layout(2, 420, 160, 96, 14, { edits: panelOn }).surface) === JSON.stringify({ x: 0, y: 0, w: 420, h: 160 }), "the card panel can be turned on");
    // a part keeps its size when moved: a card panel as big as the widget has nowhere to go, a smaller one moves
    check(L.layout(2, 420, 160, 96, 14, { edits: L.setEdit(panelOn, 2, "surface", "dx", 10) }).surface.w === 420, "a card panel as big as the widget keeps its size when pushed to the right");
    {
        const half = L.setEdit(L.setEdit(panelOn, 2, "surface", "sw", 0.5), 2, "surface", "sh", 0.5);
        const moved = L.layout(2, 420, 160, 96, 14, { edits: L.setEdit(L.setEdit(half, 2, "surface", "fx", 0.25), 2, "surface", "fy", 0.25) }).surface;
        check(moved.x === 105 && moved.y === 40 && moved.w === 210 && moved.h === 80, "the card panel can be moved: at 25 % it starts there and keeps its half-size");
    }
    check(L.layout(2, 420, 160, 96, 14, { edits: L.setEdit(panelOn, 2, "surface", "show", false) }).surface === null && L.layout(2, 420, 160, 96, 14, { edits: L.setEdit(panelOn, 2, "surface", "show", false) }).backdrop !== null, "hiding the card panel leaves the widget's background");
    // the corner buttons and the sync row: hidden or moved like the rest, and shown even where the layout has no room for them
    check(L.layout(2, 420, 160, 96, 14, { edits: L.setEdit("{}", 2, "tools", "show", false) }).tools === null, "the corner buttons can be hidden");
    const icon = L.layout(11, 64, 64, 96, 14, {});
    check(icon.tools === null, "the icon layout has no corner buttons by itself");
    check(L.layout(11, 64, 64, 96, 14, { edits: L.setEdit("{}", 11, "tools", "show", true) }).tools !== null, "...but they can be turned on");
    // layout 1 (visualizer only) uses layout 0's edits (no card)
    {
        const half = L.setEdit(L.setEdit("{}", 0, "viz", "sw", 0.5), 0, "viz", "fx", 0.1);
        check(L.layout(1, 480, 200, 96, 14, { edits: half }).vizPlace.x === 48, "layouts 0 and 1 share their edits");
    }
    // where the visualizer goes when the layout does not place it
    const v = { widthPct: 50, heightPct: 40, hAlign: 2, vAlign: 0, offX: -5, offY: 7 };
    const z = L.layout(0, 400, 200, 96, 14, { viz: v });
    check(z.vizPlace.w === 200 && z.vizPlace.h === 80 && z.vizPlace.x === 195 && z.vizPlace.y === 7, "the visualizer's own position (width, height, place, offset)");
    check(L.layout(5, 440, 200, 96, 14, {}).vizPlace.w === 440, "a layout that fills the card with the music gives it the whole card");
    // bad or empty stored text is ignored; a field at its default is dropped; reset
    check(L.layout(2, 420, 160, 96, 14, { edits: "not json" }).art.x === base.art.x, "unreadable edits are ignored");
    check(L.setEdit(L.setEdit("{}", 2, "art", "dx", 5), 2, "art", "dx", 0) === "{}", "an edit set back to its default is dropped");
    check(L.setEdit(L.setEdit("{}", 2, "art", "show", false), 2, "art", "show", undefined) === "{}", "undefined clears a field");
    check(L.resetEdits(L.setEdit(L.setEdit("{}", 2, "art", "dx", 5), 3, "art", "dx", 5), 2) === '{"3":{"art":{"dx":5}}}', "reset one layout");
    check(L.resetEdits("{\"2\":{}}") === "{}", "reset everything");
    // the cover and the progress ring can be hidden separately; hiding the cover keeps its place (the ring is drawn there)
    const ic = L.layout(11, 64, 64, 96, 14, {});
    const noCover = L.layout(11, 64, 64, 96, 14, { edits: L.setEdit("{}", 11, "art", "show", false) });
    check(noCover.hidden.art === true && JSON.stringify(noCover.art) === JSON.stringify(ic.art) && !noCover.hidden.ring, "the icon: hide the cover, keep its place and the ring");
    const noRing = L.layout(11, 64, 64, 96, 14, { edits: L.setEdit("{}", 11, "ring", "show", false) });
    check(noRing.hidden.ring === true && !noRing.hidden.art && noRing.art !== null, "the icon: hide the ring, keep the cover");
    check(L.layout(2, 420, 160, 96, 14, { edits: L.setEdit("{}", 2, "ring", "show", false) }).art !== null, "a ring edit does not touch another layout's cover");
    // every layout can hide every part it has, one by one (the others stay), and all together
    for (const m of [0, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]) {
        const ps = L.partsFor(m).map(p => p.id);
        const [w, h] = m === 0 ? [760, 220] : L.naturalSize(m);
        const base = L.layout(m, w, h, 96, 14, {});
        for (const id of ps) {
            const o = L.layout(m, w, h, 96, 14, { edits: L.setEdit("{}", m, id, "show", false) });
            check(o.hidden[id] === true, `layout ${m}: ${id} can be hidden`);
            for (const other of ps.filter(x => x !== id && x !== "ring" && x !== "viz")) {
                const key = L.partsFor(m).find(p => p.id === other).key;
                check(JSON.stringify(o[key]) === JSON.stringify(base[key]), `layout ${m}: hiding ${id} leaves ${other} alone`);
            }
        }
        let all = "{}";
        for (const id of ps) all = L.setEdit(all, m, id, "show", false);
        const none = L.layout(m, w, h, 96, 14, { edits: all });
        check(none.lyrics === null && none.controls === null && none.progress === null && none.info === null && none.clock === null && none.surface === null && none.tools === null && none.nudge === null, `layout ${m}: everything can be hidden at once`);
    }
    // which parts a layout offers
    check(L.partsFor(11).map(p => p.id).join() === "surface,art,ring,viz,tools,nudge", "the icon offers its cover and its progress ring as separate parts");
    check(L.partsFor(2).some(p => p.id === "controls") && L.partsFor(2).some(p => p.id === "lyrics"), "classic offers its buttons and its lyrics");
    check(L.partsFor(8).some(p => p.id === "clock"), "poster offers its clock");
    // the editor shows absolute positions: base rect + the stored difference is where the part now is
    for (const m of [2, 6, 11]) {
        const [w, h] = L.naturalSize(m);
        for (const id of L.partsFor(m).filter(p => p.key && L.layout(m, w, h, 96, 14, {})[p.key]).map(p => p.id)) {
            const b = L.baseRect(m, id), key = L.partsFor(m).find(p => p.id === id).key;
            check(b && b.w > 0, `layout ${m}: ${id} has a base rect`);
            const o = L.layout(m, w, h, 96, 14, { edits: L.setEdit(L.setEdit("{}", m, id, "dx", 12), m, id, "dy", 6) });
            // moved by the stored difference, but a part that would pass the widget's edge stops flush against it and keeps its size
            const wantX = Math.min(b.x + 12, w - o[key].w), wantY = Math.min(b.y + 6, h - o[key].h);
            check(Math.abs(o[key].x - wantX) <= 1 && Math.abs(o[key].y - wantY) <= 1, `layout ${m}: ${id} moves by the stored difference from its base rect`);
        }
    }
    check(L.baseRect(11, "tools") !== null, "the icon's corner buttons have a place to start from when turned on");
}

// Moving never resizes: X and Y change the place only, a size set in the Card page (sw, sh) stays the same, and a part that would
// run past the widget's edge stops flush against it with its size unchanged.
{
    const W = 1360, H = 150;
    for (const m of [2, 4, 9, 10]) {
        const base = L.layout(m, W, H, 96, 14, {});
        for (const part of L.partsFor(m).filter(p => p.key && p.size && base[p.key])) {
            const b = base[part.key];
            for (const [f, v] of [["fx", 0.2], ["fy", 0.3], ["fx", 0.9], ["fy", 0.9]]) {
                const o = L.layout(m, W, H, 96, 14, { edits: L.setEdit("{}", m, part.id, f, v) })[part.key];
                check(Math.abs(o.w - b.w) <= 1 && Math.abs(o.h - b.h) <= 1, `layout ${m}: moving ${part.id} (${f} ${v}) keeps its size (${Math.round(b.w)}x${Math.round(b.h)} -> ${Math.round(o.w)}x${Math.round(o.h)})`);
                check(o.x >= 0 && o.y >= 0 && o.x + o.w <= W + 1 && o.y + o.h <= H + 1, `layout ${m}: ${part.id} stays inside the widget`);
            }
        }
    }
    // a part that fills its space (the title text): a set size is a share of the whole widget, wherever the box is
    const e = L.setEdit(L.setEdit("{}", 10, "info", "sw", 0.1), 10, "info", "sh", 0.5);
    for (const fx of [0, 0.3, 0.6]) {
        const a = L.layout(10, W, H, 96, 14, { edits: L.setEdit(e, 10, "info", "fx", fx) }).info;
        check(a && Math.abs(a.w - 136) <= 1 && Math.abs(a.h - 75) <= 1, `a part set to 10 % x 50 % stays that size at X ${fx * 100} %`);
    }
    // 100 % at the far end is the widget's edge
    const flush = L.layout(10, W, H, 96, 14, { edits: L.setEdit(L.setEdit(e, 10, "info", "fx", 1), 10, "info", "fy", 1) }).info;
    check(flush && Math.abs(flush.x + flush.w - W) <= 1 && Math.abs(flush.y + flush.h - H) <= 1, "X and Y at 100 % put the part flush with the right and bottom edge");

    // a fixed-size element (cover, buttons, corner buttons, sync row): Width and Height set the SPACE, the element keeps its own size in it
    for (const m of [2, 4, 10]) {
        const base = L.layout(m, W, H, 96, 14, {});
        for (const id of ["art", "controls"]) {
            const part = L.partsFor(m).find(p => p.id === id); if (!part) continue; const b = base[part.key];
            if (!b) continue;
            const full = L.setEdit(L.setEdit("{}", m, id, "sw", 1), m, id, "sh", 1);
            const at = (ah, av) => L.layout(m, W, H, 96, 14, { edits: L.setEdit(L.setEdit(full, m, id, "ah", ah), m, id, "av", av) })[part.key];
            const tl = at(0, 0), mid = at(1, 1), br = at(2, 2);
            check(Math.abs(tl.w - b.w) <= 1 && Math.abs(tl.h - b.h) <= 1, `layout ${m}: ${id} keeps its size (${Math.round(b.w)}x${Math.round(b.h)}) when its space is the whole widget`);
            check(tl.x === 0 && tl.y === 0, `layout ${m}: ${id} aligned top left sits in the corner of its space`);
            check(Math.abs(mid.x - (W - mid.w) / 2) <= 1 && Math.abs(mid.y - (H - mid.h) / 2) <= 1, `layout ${m}: ${id} aligned middle is in the middle of its space`);
            check(Math.abs(br.x + br.w - W) <= 1 && Math.abs(br.y + br.h - H) <= 1, `layout ${m}: ${id} aligned bottom right sits in the far corner`);
        }
    }
    // Scale: a fixed-size element is drawn at its own size times Scale, evenly, and never past its space
    for (const m of [2, 10]) {
        const base = L.layout(m, W, H, 96, 14, {});
        for (const id of ["art", "controls", "progress", "tools", "nudge"]) {
            const part = L.partsFor(m).find(p => p.id === id);
            if (!part || !base[part.key]) continue;
            const b = base[part.key];
            const sc = (pct, extra = "{}") => L.layout(m, W, H, 96, 14, { edits: L.setEdit(L.setEdit(L.setEdit(extra, m, id, "sw", 1), m, id, "sh", 1), m, id, "sc", pct) });
            const half = sc(50)[part.key], dbl = sc(200)[part.key], huge = sc(500)[part.key];
            check(Math.abs(half.w - b.w / 2) <= 1.5 && Math.abs(half.h - b.h / 2) <= 1.5, `layout ${m}: ${id} at Scale 50 % is half its size`);
            check(Math.abs(dbl.w / dbl.h - b.w / b.h) < 0.06 || dbl.w >= W - 1 || dbl.h >= H - 1, `layout ${m}: ${id} keeps its proportions when scaled`);
            check(huge.w <= W + 1 && huge.h <= H + 1 && huge.x >= 0 && huge.y >= 0 && huge.x + huge.w <= W + 1 && huge.y + huge.h <= H + 1, `layout ${m}: ${id} at Scale 500 % stays inside the widget`);
            check(Math.abs(sc(100)[part.key].w - b.w) <= 1 && Math.abs(sc(100)[part.key].h - b.h) <= 1, `layout ${m}: ${id} at Scale 100 % is its own size`);
            check(sc(200).scale[id] !== undefined && sc(200).scale[id] >= 1, `layout ${m}: ${id} reports how much it is scaled`);
        }
    }
    // the space limits the scale: a small space holds a big element only up to its own size
    {
        const small = L.setEdit(L.setEdit(L.setEdit("{}", 2, "art", "sw", 0.05), 2, "art", "sh", 0.2), 2, "art", "sc", 400);
        const a = L.layout(2, W, H, 96, 14, { edits: small }).art;
        check(a && a.w <= 0.05 * W + 1 && a.h <= 0.2 * H + 1, "Scale 400 % in a small space stops at the space");
        check(a && Math.abs(a.w - a.h) <= 1, "the cover stays square when the space is not");
    }
    // margin and padding never make a fixed-size element smaller: they only move it inside its space; a part that fills its space shrinks
    for (const m of [2, 4, 10]) {
        const base = L.layout(m, W, H, 96, 14, {});
        for (const id of ["art", "controls", "progress", "tools", "nudge"]) {
            const part = L.partsFor(m).find(p => p.id === id);
            if (!part || !base[part.key]) continue;
            const b = base[part.key];
            for (const f of ["ml", "mr", "mt", "mb", "pl", "pr", "pt", "pb"]) {
                const o = L.layout(m, W, H, 96, 14, { edits: L.setEdit("{}", m, id, f, 20) })[part.key];
                check(Math.abs(o.w - b.w) <= 1.5 && Math.abs(o.h - b.h) <= 1.5, `layout ${m}: ${id} keeps its size with ${f} set (${Math.round(b.w)}x${Math.round(b.h)} -> ${Math.round(o.w)}x${Math.round(o.h)})`);
                check(o.x >= 0 && o.y >= 0 && o.x + o.w <= W + 1 && o.y + o.h <= H + 1, `layout ${m}: ${id} stays inside the widget with ${f} set`);
            }
        }
    }
    {   // in a space bigger than the element, margin pushes it from the side it is aligned to
        const full = L.setEdit(L.setEdit("{}", 2, "art", "sw", 1), 2, "art", "sh", 1);
        const left = L.layout(2, W, H, 96, 14, { edits: L.setEdit(full, 2, "art", "ml", 30) }).art;
        const right = L.layout(2, W, H, 96, 14, { edits: L.setEdit(L.setEdit(L.setEdit(full, 2, "art", "ah", 2), 2, "art", "av", 2), 2, "art", "mr", 30) }).art;
        const bottom = L.layout(2, W, H, 96, 14, { edits: L.setEdit(L.setEdit(L.setEdit(full, 2, "art", "ah", 2), 2, "art", "av", 2), 2, "art", "mb", 10) }).art;
        check(Math.abs(left.x - 30 * W / L.naturalSize(2)[0]) <= 1, "a left margin pushes a left-aligned element in by that much");
        check(Math.abs(right.x + right.w - (W - 30 * W / L.naturalSize(2)[0])) <= 1, "a right margin pushes a right-aligned element in from the right edge");
        check(bottom.y + bottom.h < H, "a bottom margin lifts a bottom-aligned element off the edge");
        const fill = L.layout(2, W, H, 96, 14, { edits: L.setEdit("{}", 2, "info", "ml", 20) }).info;
        const fillBase = L.layout(2, W, H, 96, 14, {}).info;
        check(fill.w < fillBase.w, "a part that fills its space gets smaller with margin");
    }
    // every part can be aligned: a part that fills its space takes Scale of it (below 100 %) and sits where Align says
for (const m of [2, 10]) {
    for (const part of L.partsFor(m).filter(p => p.size && !p.fixed && !p.own)) {
        const base = L.layout(m, W, H, 96, 14, {})[part.key];
        if (!base) continue;
        const at = (ah, av) => L.layout(m, W, H, 96, 14, { edits: L.setEdit(L.setEdit(L.setEdit("{}", m, part.id, "sc", 50), m, part.id, "ah", ah), m, part.id, "av", av) })[part.key];
        const tl = at(0, 0), mid = at(1, 1), br = at(2, 2);
        check(Math.abs(tl.w - base.w / 2) <= 1.5 && Math.abs(tl.h - base.h / 2) <= 1.5, `layout ${m}: ${part.id} at Scale 50 % takes half its space`);
        check(Math.abs(tl.x - base.x) <= 1 && Math.abs(tl.y - base.y) <= 1, `layout ${m}: ${part.id} aligned top left`);
        check(Math.abs(mid.x + mid.w / 2 - (base.x + base.w / 2)) <= 1 && Math.abs(mid.y + mid.h / 2 - (base.y + base.h / 2)) <= 1, `layout ${m}: ${part.id} centered`);
        check(Math.abs(br.x + br.w - (base.x + base.w)) <= 1 && Math.abs(br.y + br.h - (base.y + base.h)) <= 1, `layout ${m}: ${part.id} aligned bottom right`);
        const full = L.layout(m, W, H, 96, 14, { edits: L.setEdit(L.setEdit("{}", m, part.id, "ah", 2), m, part.id, "av", 2) })[part.key];
        check(Math.abs(full.w - base.w) <= 1 && Math.abs(full.h - base.h) <= 1, `layout ${m}: ${part.id} at Scale 100 % still fills its space`);
    }
}
// the Color setting: a part marked "from the cover" is reported as such, in every layout, and only the parts that offer it
for (const m of [0, 1, 2, 3, 4, 6, 9, 10, 11]) {
    check(typeof L.layout(m, W, H, 96, 14, {}).tint === "object", `layout ${m}: reports which parts are colored from the cover`);
    for (const part of L.partsFor(m)) {
        const o = L.layout(m, W, H, 96, 14, { edits: L.setEdit("{}", m, part.id, "cc", 1) });
        check(!!o.tint[part.id] === !!part.tint, `layout ${m}: ${part.id} ${part.tint ? "can" : "cannot"} be colored from the cover`);
        const same = L.layout(m, W, H, 96, 14, {}), cmp = ["art", "info", "controls", "progress", "lyrics", "clock", "tools", "nudge"];
        check(cmp.every(k => JSON.stringify(o[k]) === JSON.stringify(same[k])), `layout ${m}: coloring ${part.id} moves nothing`);
    }
}
// the title block places its own lines from Align, so Align shows even at Scale 100 %; and setting Align moves no rectangle
{
    for (const m of [2, 10]) {
        const base = L.layout(m, W, H, 96, 14, {});
        const o = L.layout(m, W, H, 96, 14, { edits: L.setEdit(L.setEdit("{}", m, "info", "ah", 2), m, "info", "av", 2) });
        check(o.place.info && o.place.info.ah === 2 && o.place.info.av === 2, `layout ${m}: the title block is told where Align puts its lines`);
        check(JSON.stringify(o.info) === JSON.stringify(base.info), `layout ${m}: Align on the title block moves nothing else`);
        const left = L.layout(m, W, H, 96, 14, { edits: L.setEdit(L.setEdit("{}", m, "info", "ah", 0), m, "info", "av", 0) });
        check(left.place.info && left.place.info.ah === 0, `layout ${m}: Left and Top are kept as a choice, not dropped as the default`);
        check(!base.place.info, `layout ${m}: no Align set, no placement`);
    }
}
// the seek bar keeps its own size inside its space, and Align moves it: with the space as big as the widget it goes to the corner asked for
for (const m of [2, 3, 4, 6, 9, 10]) {
    const base = L.layout(m, W, H, 96, 14, {}).progress;
    const space = L.setEdit(L.setEdit("{}", m, "progress", "sw", 1), m, "progress", "sh", 1);
    const at = (ah, av) => L.layout(m, W, H, 96, 14, { edits: L.setEdit(L.setEdit(space, m, "progress", "ah", ah), m, "progress", "av", av) }).progress;
    const tl = at(0, 0), br = at(2, 2), mid = at(1, 1);
    check(Math.abs(tl.w - base.w) <= 1 && Math.abs(tl.h - base.h) <= 1 && Math.abs(br.h - base.h) <= 1, `layout ${m}: the seek bar keeps its size in a space as big as the widget`);
    check(tl.x === 0 && tl.y === 0, `layout ${m}: the seek bar goes top left`);
    check(Math.abs(br.x + br.w - W) <= 1 && Math.abs(br.y + br.h - H) <= 1, `layout ${m}: the seek bar goes bottom right`);
    check(Math.abs(mid.y + mid.h / 2 - H / 2) <= 1, `layout ${m}: the seek bar goes to the middle`);
    check(tl.y !== br.y, `layout ${m}: Align moves the seek bar up and down`);
}
// the case from the Card page: the buttons' space is the whole widget (Width 100 %), however far X was set
    {
        const x = L.setEdit(L.setEdit(L.setEdit(L.setEdit("{}", 10, "controls", "fx", 1), 10, "controls", "sw", 1), 10, "controls", "sh", 1), 10, "controls", "fy", 0);
        const c = L.layout(10, W, H, 96, 14, { edits: x }).controls;
        check(c && c.w >= 100 && c.h >= 30, `the buttons are still there (not shrunk to nothing) with X 100 % and Width 100 %: ${c && Math.round(c.w)}x${c && Math.round(c.h)}`);
    }
    // the corner buttons side by side or stacked have the size of that arrangement, and a space bigger than them only places them
    {
        const on = L.setEdit("{}", 10, "tools", "show", true);
        const row = L.layout(10, W, H, 96, 14, { edits: L.setEdit(on, 10, "tools", "orient", 1) }).tools;
        const col = L.layout(10, W, H, 96, 14, { edits: L.setEdit(on, 10, "tools", "orient", 2) }).tools;
        check(row && col && row.w > row.h && col.h > col.w, "corner buttons: side by side is wide, stacked is tall");
    }
}

// The corner buttons and the sync row follow what the Card page's switch shows: on by default only where the layout has room for them at
// its own natural size, whatever size the widget is. Turned on there, they show; turned off, they never do.
for (const m of [2, 3, 4, 6, 9, 10, 11]) {
    const n = L.naturalSize(m);
    for (const id of ["tools", "nudge"]) {
        const key = L.partsFor(m).find(p => p.id === id).key;
        const switchOn = !!L.layout(m, n[0], n[1], 96, 14, {})[key];     // what the Card page shows without any edit
        for (const [w, h] of [[n[0], n[1]], [1360, 150], [900, 300], [300, 120], [420, 160]]) {
            const shown = !!L.layout(m, w, h, 96, 14, {})[key];
            check(!shown || switchOn, `layout ${m}, ${w}x${h}: the ${id} are not shown while the Card page says Hidden`);
            const off = L.layout(m, w, h, 96, 14, { edits: L.setEdit("{}", m, id, "show", false) })[key];
            check(off === null, `layout ${m}, ${w}x${h}: the ${id} are hidden when turned off`);
            const on = L.layout(m, w, h, 96, 14, { edits: L.setEdit("{}", m, id, "show", true) })[key];
            check(on && on.w > 0 && on.x >= 0 && on.y >= 0 && on.x + on.w <= w + 1 && on.y + on.h <= h + 1, `layout ${m}, ${w}x${h}: the ${id} show inside the widget when turned on`);
        }
    }
}

if (failures) process.exit(1);
console.log("layouts: ok");

