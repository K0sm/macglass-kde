# MacGlass — "Aggiungi o rimuovi moduli": caricato da install.sh (--modules, o rieseguendolo da installato).
# Mostra lo stato reale di ogni modulo, raccoglie le modifiche e le applica tutte insieme; poi esce.
# Le opzioni da riga di comando (--dock=…, --no-dock, --menu-bar, --keep-panels, --desk-widget, --no-desk-widget,
# --firefox, --no-firefox, --glass, --no-glass, --city=…, --desk-screens=…, --desk-pos=…) preimpostano le scelte; con --yes si applicano subito.

TUI_STEPS=("Check" "Choose" "Apply" "Done")
M_CHOOSE=1 M_APPLY=2 M_DONE=3
TUI_TITLE="add or remove parts"

tui_screen $M_CHOOSE
tui_info "Looking at what is installed…"
ff_find_profile
HAVE_KREMA=0; pacman -Q krema >/dev/null 2>&1 && HAVE_KREMA=1
cur_dock=0; dock_enabled && cur_dock=1
cur_mode="$(dock_mode_current)"
cur_bar=0; menubar_present && cur_bar=1
cur_desk=0; desk_present && cur_desk=1
cur_place="$(desk_place_current)"
cur_ff=0; firefox_present && cur_ff=1
cur_glass=0; [[ "$(kreadconfig6 --file macglassrc --group Icons --key Glass --default true 2>/dev/null)" == true ]] && cur_glass=1

new_dock=${DO_DOCK:-$cur_dock} new_mode=${DOCK_MODE:-$cur_mode} new_bar=${DO_LAYOUT:-$cur_bar}
new_desk=${DO_DESK:-$cur_desk} new_ff=${DO_FIREFOX:-$cur_ff} new_glass=${GLASS:-$cur_glass} desk_conf=0
[[ $HAVE_KREMA == 1 ]] || new_dock=0
[[ -n "$FFPROF" ]] || new_ff=0
# una colonna nuova, o --city=…: si chiedono subito città e calendario
if [[ $new_desk == 1 && ( $cur_desk == 0 || -n "$DESK_CITY_ARG" ) ]]; then desk_ask $M_CHOOSE; desk_conf=1
# solo --desk-screens / --desk-pos: si sposta la colonna senza toccare città e calendario
elif [[ $new_desk == 1 && -n "$DESK_SCREENS_ARG$DESK_POS_ARG" ]]; then desk_ask_place $M_CHOOSE; fi

m_mark() {   # m_mark <nuovo> <attuale>
    local m; [[ $1 == 1 ]] && m="${GR}[✓]${C0}" || m="[ ]"
    [[ $1 == "$2" ]] || m+=" ${YE}$([[ $1 == 1 ]] && echo "will be added" || echo "will be removed")${C0} "
    printf '%s' "$m"
}
m_changes() {   # elenco leggibile delle modifiche in sospeso
    [[ $new_dock != "$cur_dock" ]] && echo "$([[ $new_dock == 1 ]] && echo "Turn the dock on" || echo "Turn the dock off")"
    [[ $new_mode != "$cur_mode" ]] && echo "Dock: $(dock_mode_label "$new_mode" | tr '[:upper:]' '[:lower:]')"
    [[ $new_bar != "$cur_bar" ]] && echo "$([[ $new_bar == 1 ]] && echo "Add the menu bar (replaces your panels)" || echo "Remove the menu bar (Plasma's standard panel comes back if no other panel is left)")"
    [[ $new_desk != "$cur_desk" ]] && echo "$([[ $new_desk == 1 ]] && echo "Add the desk widget" || echo "Remove the desk widget")"
    [[ $new_desk == 1 && $cur_desk == 1 && -n "$DESK_SCREENS" && "$DESK_SCREENS $DESK_POS" != "$cur_place" ]] && echo "Desk widget: $(desk_place_label)"
    [[ $new_desk == 1 && $desk_conf == 1 && $cur_desk == 1 ]] && echo "Desk widget: weather for ${DESK_LABEL:-"(city not set)"}, calendar $([[ $DESK_CAL == 1 ]] && echo "next $DESK_DAYS days" || echo "hidden")"
    [[ $new_ff != "$cur_ff" ]] && echo "$([[ $new_ff == 1 ]] && echo "Firefox: add the MacGlass look" || echo "Firefox: remove the MacGlass look")"
    [[ $new_glass != "$cur_glass" ]] && echo "App icons: $([[ $new_glass == 1 ]] && echo "liquid glass" || echo "plain WhiteSur")"
    return 0
}

if [[ $TUI_ASK == 1 ]]; then
    pick=0 n=0
    while (( n++ < 200 )); do
        tui_screen $M_CHOOSE
        tui_box "$CY" "Add or remove parts" \
            "Enter switches a part on or off. Nothing changes until you choose ${B}Apply changes${C0}." \
            "${D}The theme itself (colours, windows, icons) stays. To remove everything, choose Remove MacGlass completely.${C0}"
        items=(
            "$(m_mark $new_dock $cur_dock) Dock (Krema)$([[ $HAVE_KREMA == 1 ]] || echo " ${D}— not installed${C0}")"
            "      Dock behaviour: $(dock_mode_label "$new_mode")$([[ $new_mode == "$cur_mode" ]] || echo " ${YE}(changed)${C0}")"
            "$(m_mark $new_bar $cur_bar) Menu bar (replaces your panels)"
            "$(m_mark $new_desk $cur_desk) Desk widget (clock, weather, calendar, system)"
            "      Desk widget: choose city and calendar$([[ $desk_conf == 1 ]] && echo " ${YE}(changed)${C0}")"
            "      Desk widget: monitors and position — $([[ -n "$DESK_SCREENS" ]] && desk_place_label || { [[ -n "$cur_place" ]] && { read -r DESK_SCREENS DESK_POS <<<"$cur_place"; desk_place_label; DESK_SCREENS= DESK_POS=; } || echo "not placed"; })$([[ -n "$DESK_SCREENS" && "$DESK_SCREENS $DESK_POS" != "$cur_place" ]] && echo " ${YE}(changed)${C0}")"
            "$(m_mark $new_ff $cur_ff) Firefox look (traffic lights, Safari-style address bar)$([[ -n "$FFPROF" ]] || echo " ${D}— no profile${C0}")"
            "$(m_mark $new_glass $cur_glass) Liquid-glass app icons"
            "${B}Apply changes${C0}"
            "Remove MacGlass completely"
            "Cancel"
        )
        tui_menu pick "$pick" "${items[@]}"
        case $pick in
            0) if [[ $HAVE_KREMA == 1 ]]; then new_dock=$(( 1 - new_dock ))
               else tui_warn "Krema is not installed: run ./install.sh and choose \"Reinstall or update everything\"."; tui_pause; fi ;;
            1) tui_screen $M_CHOOSE; dock_ask_mode new_mode "$new_mode"; new_dock=$HAVE_KREMA ;;
            2) new_bar=$(( 1 - new_bar )) ;;
            3) new_desk=$(( 1 - new_desk ))
               [[ $new_desk == 1 && $cur_desk == 0 && $desk_conf == 0 ]] && { desk_ask $M_CHOOSE; desk_conf=1; } ;;
            4) desk_ask $M_CHOOSE; desk_conf=1 new_desk=1 ;;
            5) desk_ask_place $M_CHOOSE; new_desk=1 ;;
            6) if [[ -n "$FFPROF" ]]; then new_ff=$(( 1 - new_ff ))
               else tui_warn "No Firefox profile found: open Firefox once, then come back."; tui_pause; fi ;;
            7) new_glass=$(( 1 - new_glass )) ;;
            8) break ;;
            9) exec "$HERE/uninstall.sh" ;;
            10) echo; tui_ok "Cancelled. Nothing was changed."; rm -f "$TUI_LOG"; exit 0 ;;
        esac
    done
fi

mapfile -t CHANGES < <(m_changes)
if (( ${#CHANGES[@]} == 0 )); then echo; tui_ok "Nothing to change."; rm -f "$TUI_LOG"; exit 0; fi
if [[ $new_dock == 0 && $new_bar == 1 && ( $cur_dock == 1 || $cur_bar == 0 ) ]]; then
    tui_warn "Without the dock the MacGlass menu bar has no task bar: open apps with the launcher (Meta) or Alt+Tab."
fi

# ── Applica ──────────────────────────────────────────────────────────────────
tui_screen $M_APPLY
BKM="$MG/backups/modules-$TS"
m_backup() {   # solo per sicurezza: uninstall.sh usa i backup setup-*, questi no
    local f
    mkdir -p "$BKM"
    for f in plasma-org.kde.plasma.desktop-appletsrc plasmashellrc kremarc macglassrc autostart/com.bhyoo.krema.autostart.desktop; do
        [[ -e "$CONF/$f" ]] && { mkdir -p "$BKM/$(dirname "$f")"; cp -a "$CONF/$f" "$BKM/$f"; }
    done
    return 0
}
m_firefox_on() { firefox_record; firefox_on; }
tui_run "Saving the settings that change" m_backup

[[ $new_mode != "$cur_mode" ]] && tui_run "Dock behaviour: $(dock_mode_label "$new_mode" | tr '[:upper:]' '[:lower:]')" dock_set_mode "$new_mode"
if [[ $new_dock == 1 && ( $cur_dock == 0 || $new_mode != "$cur_mode" ) ]]; then tui_run "Starting the dock" dock_on
elif [[ $new_dock == 0 && $cur_dock == 1 ]]; then tui_run "Turning the dock off" dock_off; fi

if [[ $new_bar == 1 && $cur_bar == 0 ]]; then
    tui_info "Your panels are replaced; the screen may flicker for a moment."
    tui_run "Building the menu bar" menubar_on
elif [[ $new_bar == 0 && $cur_bar == 1 ]]; then tui_run "Removing the menu bar" menubar_off; fi

if [[ $new_desk == 1 && ( $cur_desk == 0 || $desk_conf == 1 ) ]]; then
    tui_run "Desk widget ($(desk_place_label))" desk_on
elif [[ $new_desk == 1 && -n "$DESK_SCREENS" && "$DESK_SCREENS $DESK_POS" != "$cur_place" ]]; then
    tui_run "Desk widget: $(desk_place_label)" desk_place
elif [[ $new_desk == 0 && $cur_desk == 1 ]]; then tui_run "Removing the desk widget" desk_off; fi

if [[ $new_ff == 1 && $cur_ff == 0 ]]; then tui_run "Firefox: traffic lights + Safari-style address bar" m_firefox_on
elif [[ $new_ff == 0 && $cur_ff == 1 ]]; then tui_run "Firefox: removing the MacGlass look" firefox_off; fi

if [[ $new_glass != "$cur_glass" ]]; then
    tui_run "App icons: $([[ $new_glass == 1 ]] && echo "liquid glass" || echo "plain") (rebuilding)" "$BIN/macglass-glass" "$([[ $new_glass == 1 ]] && echo on || echo off)"
fi

# ── Fatto ────────────────────────────────────────────────────────────────────
tui_screen $M_DONE
lines=(); for c in "${CHANGES[@]}"; do lines+=("${GR}✓${C0} $c"); done
[[ $new_ff != "$cur_ff" ]] && lines+=("${D}Restart Firefox to see the change.${C0}")
tui_box "$GR" "✓ Done" "${lines[@]}" "--" \
    "${D}Settings before this change: $(tui_short "$BKM")${C0}" \
    "${D}Log: $(tui_short "$TUI_LOG")${C0}"
echo
exit 0
