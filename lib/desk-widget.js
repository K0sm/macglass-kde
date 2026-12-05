// MacGlass — colonna "Alley Desk Column" sul desktop (Plasma scripting API, eseguito via evaluateScript).
// L'installer antepone "var CFG = {...};" (città e calendario, applicati a tutte le colonne) e
// "var PLACE = {screens: "main"|"all"|[0, 2, …], pos: "left"|"center"|"right"};".
// Schermo 0 = monitor principale. La colonna viene aggiunta dove manca, spostata nella posizione scelta
// dove c'è già e tolta dagli schermi non scelti. Plasma 6 ignora "geometry" sulle applet già posate
// (le posizioni stanno in ItemGeometries-* del contenitore): per spostarla la si ricrea con la sua configurazione.
var ID = "org.macglass.alleydesk";
var W = 720, H = 1120, MARGIN = 32, TOP = 112;
var P = typeof PLACE === "undefined" ? { screens: "main", pos: "right" } : PLACE;

function configure(w) {
    if (typeof CFG === "undefined") return;
    w.currentConfigGroup = ["General"];
    for (var k in CFG) w.writeConfig(k, CFG[k]);
    w.reloadConfig();
}

function copyConfig(w) {
    var out = {};
    w.currentConfigGroup = ["General"];
    var ks = w.configKeys;
    for (var i = 0; i < ks.length; i++) out[ks[i]] = w.readConfig(ks[i]);
    return out;
}

function pasteConfig(w, cfg) {
    w.currentConfigGroup = ["General"];
    for (var k in cfg) w.writeConfig(k, cfg[k]);
    w.reloadConfig();
}

function wanted(screen) {
    if (P.screens === "all") return true;
    if (P.screens === "main") return screen === 0;
    return P.screens.indexOf(screen) >= 0;
}

// coordinate relative al desktop di quello schermo
function left(g, w) {
    if (P.pos === "left") return MARGIN;
    if (P.pos === "center") return Math.max(0, Math.round((g.width - w) / 2));
    return Math.max(0, g.width - w - MARGIN);
}

var ds = desktops();
for (var i = 0; i < ds.length; i++) {
    var d = ds[i];
    if (d.screen < 0) continue;
    var ws = d.widgets(ID);
    if (!wanted(d.screen)) {
        for (var r = 0; r < ws.length; r++) ws[r].remove();
        if (ws.length) print("MACGLASS_DESK removed " + d.screen + "\n");
        continue;
    }
    var g = screenGeometry(d.screen);
    var y = Math.min(TOP, Math.max(0, g.height - H));
    if (ws.length === 0) {
        var x = left(g, W);
        ws = [d.addWidget(ID, x, y, W, H)];
        ws[0].geometry = QRectF(x, y, W, H);
        print("MACGLASS_DESK added " + d.screen + "\n");
    } else {
        for (var j = 0; j < ws.length; j++) {
            var o = ws[j].geometry, nx = left(g, o.width);
            if (Math.abs(o.x - nx) < 2) continue;
            var keep = copyConfig(ws[j]), ow = o.width, oh = o.height;
            ws[j].remove();
            ws[j] = d.addWidget(ID, nx, y, ow, oh);
            ws[j].geometry = QRectF(nx, y, ow, oh);
            pasteConfig(ws[j], keep);
        }
        print("MACGLASS_DESK placed " + d.screen + "\n");
    }
    for (var c = 0; c < ws.length; c++) configure(ws[c]);
}
