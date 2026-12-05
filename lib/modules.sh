# MacGlass — moduli facoltativi (dock, barra dei menu, colonna sul desktop, Firefox): domande, attivazione e
# rimozione. Caricato da install.sh, sia per l'installazione completa sia per "Aggiungi o rimuovi moduli".
# Usa: HERE DATA CONF MG LOGO, le funzioni di tui.sh e kw (install.sh).

KREMA_AUTOSTART="$CONF/autostart/com.bhyoo.krema.autostart.desktop"

# ── Plasma ───────────────────────────────────────────────────────────────────
plasma_wait() {   # Plasma può essere appena stato riavviato
    local i
    for i in $(seq 30); do qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript 'print(1)' >/dev/null 2>&1 && return 0; sleep 1; done
    return 1
}
plasma_js() { plasma_wait && qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$1"; }

# ── Dock (Krema) ─────────────────────────────────────────────────────────────
DOCK_MODES=(dodge autohide always)
DOCK_LABELS=("Hide only when a window gets close to it" "Hide automatically (show at the screen edge)" "Always visible, on top of everything")
dock_mode_label() { local i; for i in "${!DOCK_MODES[@]}"; do [[ ${DOCK_MODES[i]} == "$1" ]] && echo "${DOCK_LABELS[i]}"; done; return 0; }
dock_mode_index() { local i; for i in "${!DOCK_MODES[@]}"; do [[ ${DOCK_MODES[i]} == "$1" ]] && { echo "$i"; return 0; }; done; echo 0; }
dock_mode_current() {
    case "$(kreadconfig6 --file kremarc --group General --key VisibilityMode 2>/dev/null || true)" in
        0) echo always ;; 1) echo autohide ;; *) echo dodge ;;
    esac
}
dock_set_mode() {   # dock_set_mode dodge|autohide|always — VisibilityMode di Krema: 0 sempre, 1 nascondi, 2 schiva
    local v=2 g
    case "$1" in autohide) v=1 ;; always) v=0 ;; esac
    kw kremarc General VisibilityMode "$v"
    kw kremarc General DodgeActiveOnly false
    # "sempre visibile" sopra le finestre: non riserva spazio, le finestre massimizzate gli passano sotto
    kw kremarc General ReserveScreenSpace false
    # le impostazioni per schermo ([Screen-<nome>]) prevalgono su [General]
    while IFS= read -r g; do
        kwriteconfig6 --file kremarc --group "$g" --key VisibilityMode --delete
    done < <(sed -n 's/^\[\(Screen-[^]]*\)\]$/\1/p' "$CONF/kremarc" 2>/dev/null)
}
dock_enabled() {   # l'avvio automatico di Krema è di sistema: MacGlass lo spegne con un file Hidden=true dell'utente
    pacman -Q krema >/dev/null 2>&1 || return 1
    ! grep -qsx 'Hidden=true' "$KREMA_AUTOSTART"
}
dock_restart() {
    local pid
    for pid in $(pgrep -x -u "$(id -u)" krema || true); do kill "$pid" 2>/dev/null || true; done
    sleep 1; setsid -f krema >/dev/null 2>&1
}
dock_on() {
    grep -qsx 'Hidden=true' "$KREMA_AUTOSTART" && rm -f "$KREMA_AUTOSTART"
    [[ "${MACGLASS_NO_RELOAD:-0}" == 1 ]] || dock_restart
}
dock_off() {
    local pid
    mkdir -p "$CONF/autostart"
    printf '[Desktop Entry]\nHidden=true\n' > "$KREMA_AUTOSTART"
    for pid in $(pgrep -x -u "$(id -u)" krema || true); do kill "$pid" 2>/dev/null || true; done
}
dock_ask_mode() {   # dock_ask_mode <var> <predefinito>
    tui_box "$CY" "Dock behaviour" \
        "${B}Hide only when a window gets close${C0}: the dock stays until a window touches it." \
        "${B}Hide automatically${C0}: hidden until the pointer reaches the bottom edge." \
        "${B}Always visible${C0}: always shown, above every window." \
        "${D}Change it later: ./install.sh --modules (or right-click the dock → Settings).${C0}"
    local m; tui_menu m "$(dock_mode_index "$2")" "${DOCK_LABELS[@]}"
    printf -v "$1" '%s' "${DOCK_MODES[m]}"
}

# ── Barra dei menu ───────────────────────────────────────────────────────────
menubar_present() {
    [[ "$(plasma_js 'var n = 0; panels().forEach(function (p) { n += p.widgets("org.macglass.notificationcenter").length; }); print(n);' 2>/dev/null)" =~ ^[1-9] ]]
}
menubar_on() {
    plasma_js "$(cat "$HERE/lib/menubar.js")"
    sleep 2
    systemctl --user stop plasma-plasmashell.service
    python3 -I "$HERE/lib/configure-menubar.py" "$LOGO" || { systemctl --user start plasma-plasmashell.service; return 1; }
    systemctl --user start plasma-plasmashell.service
}
menubar_off() {   # toglie la barra MacGlass; se non resta nessun pannello rimette quello standard di Plasma
    plasma_js 'var ps = panels();
for (var i = 0; i < ps.length; i++) if (ps[i].widgets("org.macglass.notificationcenter").length > 0) ps[i].remove();
if (panels().length === 0) loadTemplate("org.kde.plasma.desktop.defaultPanel");
print("MACGLASS_PANELS " + panels().length);'
}

# ── Colonna Alley sul desktop ────────────────────────────────────────────────
DESK_CITY= DESK_LABEL= DESK_LAT= DESK_LON= DESK_CAL=1 DESK_DAYS=7
# monitor: main (schermo 0 = principale), all, oppure elenco "0,2"; posizione: left, center, right
DESK_SCREENS= DESK_POS= DESK_POS_NAMES=(left center right)
desk_setup() { python3 -I "$HERE/lib/desk-widget-setup.py" "$@" 2>/dev/null || true; }
desk_present() {
    [[ "$(plasma_js 'var n = 0; desktops().forEach(function (d) { n += d.widgets("org.macglass.alleydesk").length; }); print(n);' 2>/dev/null)" =~ ^[1-9] ]]
}
desk_screens() {   # un monitor per riga: indice Plasma\tetichetta (nome dell'uscita, risoluzione)
    local names
    names="$(kscreen-doctor -o 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | awk '/^Output:/{n=$3} /Geometry:/{print $2 " " $3 "\t" n}')" || true
    plasma_js 'desktops().forEach(function (d) { if (d.screen < 0) return; var g = screenGeometry(d.screen);
        print(d.screen + "\t" + g.x + "," + g.y + " " + g.width + "x" + g.height + "\n"); });' 2>/dev/null | sort -n |
    while IFS=$'\t' read -r i geo; do
        [[ -n "$i" ]] || continue
        local name; name="$(awk -F'\t' -v g="$geo" '$1 == g { print $2 }' <<<"$names")"
        printf '%s\t%s%s%s\n' "$i" "${name:+$name · }" "${geo#* }" "$([[ $i == 0 ]] && echo " (main)")"
    done
}
desk_place_current() {   # "<monitor> <posizione>" delle colonne presenti, vuoto se non ce ne sono
    plasma_js 'var on = [], pos = "", n = 0;
        desktops().forEach(function (d) { if (d.screen < 0) return; n++; var ws = d.widgets("org.macglass.alleydesk");
            if (!ws.length) return; on.push(d.screen);
            if (pos === "") { var g = ws[0].geometry, c = (g.x + g.width / 2) / screenGeometry(d.screen).width;
                pos = c < 1 / 3 ? "left" : c > 2 / 3 ? "right" : "center"; } });
        on.sort(function (a, b) { return a - b; });
        if (on.length) print((on.length === n && n > 1 ? "all" : on.join(",") === "0" ? "main" : on.join(",")) + " " + pos);' 2>/dev/null || true
}
desk_place_label() {   # testo leggibile per DESK_SCREENS / DESK_POS
    local s
    case $DESK_SCREENS in main|"") s="main monitor" ;; all) s="all monitors" ;; *) s="monitors $(tr ',' '\n' <<<"$DESK_SCREENS" | awk '{printf "%s%d", (NR > 1 ? ", " : ""), $1 + 1}')" ;; esac
    echo "$s, ${DESK_POS:-right}"
}
desk_ask_place() {   # desk_ask_place <passo>: su quali monitor e in che posizione (--desk-screens / --desk-pos saltano la domanda)
    local step=$1 cur scr pos lines s t n i on opts
    read -r scr pos <<<"$(desk_place_current)" || true
    DESK_SCREENS=${DESK_SCREENS_ARG:-${DESK_SCREENS:-${scr:-main}}}
    DESK_POS=${DESK_POS_ARG:-${DESK_POS:-${pos:-right}}}
    mapfile -t lines < <(desk_screens)
    if (( ${#lines[@]} < 2 )); then DESK_SCREENS=main
    elif [[ -z "$DESK_SCREENS_ARG" ]]; then
        tui_screen "$step"
        tui_box "$CY" "Desk widget — monitors" "You have ${B}${#lines[@]} monitors${C0}. Where should the column appear?"
        case $DESK_SCREENS in main) t=0 ;; all) t=1 ;; *) t=2 ;; esac
        tui_menu s "$t" "Main monitor only ($(cut -f2 <<<"${lines[0]}"))" "All monitors" "Choose monitors"
        case $s in
            0) DESK_SCREENS=main ;;
            1) DESK_SCREENS=all ;;
            2) on=(); for i in "${!lines[@]}"; do
                   case $DESK_SCREENS in main) on[i]=$(( i == 0 )) ;; all) on[i]=1 ;;
                       *) [[ ",$DESK_SCREENS," == *",$(cut -f1 <<<"${lines[i]}"),"* ]] && on[i]=1 || on[i]=0 ;; esac
               done
               t=0 n=0
               # limite di sicurezza: senza input (EOF) tui_menu ripeterebbe la stessa scelta all'infinito
               while (( n++ < 100 )); do
                   tui_screen "$step"
                   tui_box "$CY" "Desk widget — monitors" "Enter switches a monitor on/off; choose ${B}Done${C0} when ready."
                   opts=(); for i in "${!lines[@]}"; do opts+=("$([[ ${on[i]} == 1 ]] && echo "[✓]" || echo "[ ]") $(cut -f2 <<<"${lines[i]}")"); done
                   tui_menu t "$t" "${opts[@]}" "Done"
                   (( t >= ${#lines[@]} )) && break
                   on[t]=$(( 1 - on[t] ))
               done
               DESK_SCREENS=; for i in "${!lines[@]}"; do [[ ${on[i]} == 1 ]] && DESK_SCREENS+="${DESK_SCREENS:+,}$(cut -f1 <<<"${lines[i]}")"; done
               [[ -n "$DESK_SCREENS" ]] || { tui_warn "No monitor chosen: the column goes on the main monitor."; DESK_SCREENS=main; }
               [[ $DESK_SCREENS == 0 ]] && DESK_SCREENS=main
               (( ${#lines[@]} > 1 )) && [[ $(tr ',' '\n' <<<"$DESK_SCREENS" | wc -l) == "${#lines[@]}" ]] && DESK_SCREENS=all ;;
        esac
    fi
    if [[ -z "$DESK_POS_ARG" ]]; then
        tui_screen "$step"
        tui_box "$CY" "Desk widget — position" "Which side of the screen? ${D}You can still drag it afterwards (right-click the desktop → Enter Edit Mode).${C0}"
        case $DESK_POS in left) t=0 ;; center) t=1 ;; *) t=2 ;; esac
        tui_menu s "$t" "Left" "Center" "Right"
        DESK_POS=${DESK_POS_NAMES[s]}
    fi
    echo
}
desk_place_js() {   # intestazione JS con monitor e posizione per lib/desk-widget.js
    local scr=${DESK_SCREENS:-main}
    [[ $scr == main || $scr == all ]] && scr="\"$scr\"" || scr="[$scr]"
    printf 'var PLACE = { screens: %s, pos: "%s" };\n' "$scr" "${DESK_POS:-right}"
}
desk_ask() {   # desk_ask <passo>: città del meteo e calendari, scritti poi da desk_on
    local step=$1 q="$DESK_CITY_ARG" ans r c k dd found labels
    [[ -n "$q" ]] || q="$(desk_setup tzcity)"
    while :; do
        tui_screen "$step"
        tui_box "$CY" "Desk widget — weather city" \
            "The glass column on the desktop shows the weather (Open-Meteo) for one city." \
            "${D}Change it later: right-click the widget → Configure.${C0}"
        if [[ $TUI_ASK == 1 && -z "$DESK_CITY_ARG" ]]; then
            tui_cursor on; read -r -p "  City [${q:-none}]: " ans || true; [[ -n "$ans" ]] && q="$ans"
        fi
        found=(); [[ -n "$q" ]] && mapfile -t found < <(desk_setup geocode "$q")
        if (( ${#found[@]} == 0 )); then
            tui_warn "No city found for \"$q\" (or no internet connection)."
            [[ $TUI_ASK == 1 ]] || break
            tui_menu r 0 "Search again" "Skip — set the city later in the widget settings"
            DESK_CITY_ARG=; [[ $r == 0 ]] && continue || break
        fi
        labels=(); for f in "${found[@]}"; do labels+=("$(cut -f2 <<<"$f")"); done
        tui_menu c 0 "${labels[@]}" "Search for another city"
        if (( c >= ${#found[@]} )); then DESK_CITY_ARG=; continue; fi
        IFS=$'\t' read -r DESK_CITY DESK_LABEL DESK_LAT DESK_LON <<<"${found[c]}"
        break
    done

    tui_screen "$step"
    tui_box "$CY" "Desk widget — calendar" \
        "The calendar reads private ICS feeds directly, without Thunderbird or Betterbird." \
        "${D}After installation: right-click the widget → Configure → Manage calendar feeds.${C0}"
    tui_menu k 0 "Show the calendar" "Hide the calendar"
    DESK_CAL=1
    if [[ $k == 1 ]]; then DESK_CAL=0
    else
        echo
        tui_menu dd 1 "Today only" "Next 7 days" "Next 14 days" "Next 30 days"
        DESK_DAYS=$(( dd == 0 ? 1 : dd == 1 ? 7 : dd == 2 ? 14 : 30 ))
    fi
    echo
    desk_ask_place "$step"
}
desk_on() {   # colonna sui monitor scelti, nella posizione scelta; città e calendari scritti in tutte
    plasma_js "$(python3 -I "$HERE/lib/desk-widget-setup.py" js "$DESK_CITY" "${DESK_LAT:-0}" "${DESK_LON:-0}" "$DESK_CAL" "$DESK_DAYS")
$(desk_place_js)
$(cat "$HERE/lib/desk-widget.js")"
}
desk_place() {   # solo monitor e posizione: la configurazione delle colonne esistenti resta com'è
    plasma_js "$(desk_place_js)
$(cat "$HERE/lib/desk-widget.js")"
}
desk_off() {
    plasma_js 'desktops().forEach(function (d) { d.widgets("org.macglass.alleydesk").forEach(function (w) { w.remove(); }); });'
}

# ── Firefox ──────────────────────────────────────────────────────────────────
FF_PREFS='// MacGlass — traffic lights, rounded corners, Safari-style address bar (applied at every Firefox start)
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
user_pref("browser.tabs.inTitlebar", 1);
user_pref("widget.gtk.rounded-bottom-corners.enabled", true);
user_pref("browser.urlbar.trimURLs", true);
user_pref("browser.urlbar.trimHttps", true);
user_pref("browser.urlbar.trimWww", true);
user_pref("browser.urlbar.untrimOnUserInteraction.featureGate", true);'
ff_find_profile() {   # il profilo che Firefox avvia davvero: [Install…] Default=, altrimenti quello con Default=1
    local root rel
    FFPROF=""
    [[ -f "$CONF/mozilla/firefox/profiles.ini" ]] && root="$CONF/mozilla/firefox" || root="$HOME/.mozilla/firefox"
    [[ -f "$root/profiles.ini" ]] || return 0
    rel="$(awk -F= '/^\[Install/{i=1} i&&/^Default=/{print $2; exit}' "$root/profiles.ini")"
    [[ -n "$rel" ]] || rel="$(awk -F= '/^\[Profile/{p=""} /^Path=/{p=$2} /^Default=1/{if(p!=""){print p; exit}}' "$root/profiles.ini")"
    [[ -n "$rel" && -d "$root/$rel" ]] && FFPROF="$root/$rel"
    return 0
}
firefox_present() { [[ -n "$FFPROF" && "$(readlink "$FFPROF/chrome/userChrome.css" 2>/dev/null)" == "$MG/firefox/userChrome.css" ]]; }
firefox_on() {
    local line
    mkdir -p "$MG/firefox"; cp "$HERE/firefox/userChrome.css" "$MG/firefox/userChrome.css"
    mkdir -p "$FFPROF/chrome"; ln -sfn "$MG/firefox/userChrome.css" "$FFPROF/chrome/userChrome.css"
    touch "$FFPROF/user.js"
    while IFS= read -r line; do grep -qxF "$line" "$FFPROF/user.js" || echo "$line" >> "$FFPROF/user.js"; done <<<"$FF_PREFS"
}
firefox_off() {   # rimette il file dell'utente salvato nel backup, se c'era, e toglie solo le righe MacGlass
    local saved="" b
    for b in "$MG"/backups/setup-*/; do   # i nomi setup-<data> si ordinano da soli: prima il più vecchio
        [[ -d "$b" ]] || continue
        # un backup di una reinstallazione contiene già il collegamento MacGlass: non conta
        [[ "$(cat "$b/firefox/profile" 2>/dev/null)" == "$FFPROF" && -e "$b/firefox/chrome/userChrome.css" && ! -L "$b/firefox/chrome/userChrome.css" ]] && { saved="$b/firefox/chrome/userChrome.css"; break; }
    done
    [[ "$(readlink "$FFPROF/chrome/userChrome.css" 2>/dev/null)" == "$MG/firefox/userChrome.css" ]] && rm -f "$FFPROF/chrome/userChrome.css"
    [[ -n "$saved" ]] && cp -a "$saved" "$FFPROF/chrome/userChrome.css"
    if [[ -f "$FFPROF/user.js" ]]; then
        grep -vxF -f <(printf '%s\n' "$FF_PREFS") "$FFPROF/user.js" > "$FFPROF/user.js.macglass-tmp" || true
        mv "$FFPROF/user.js.macglass-tmp" "$FFPROF/user.js"
    fi
}
firefox_record() {   # i backup d'installazione che non conoscono ancora Firefox lo salvano ora, per uninstall.sh
    local b f
    for b in "$MG"/backups/setup-*/; do
        b="${b%/}"; [[ -d "$b" && ! -f "$b/firefox/profile" ]] || continue
        mkdir -p "$b/firefox"; echo "$FFPROF" > "$b/firefox/profile"
        for f in user.js chrome/userChrome.css; do
            if [[ -e "$FFPROF/$f" || -L "$FFPROF/$f" ]]; then mkdir -p "$b/firefox/$(dirname "$f")"; cp -a "$FFPROF/$f" "$b/firefox/$f"
            else echo "firefox/$f" >> "$b/created.txt"; fi
        done
    done
}
