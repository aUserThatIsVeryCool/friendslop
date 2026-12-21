"""Generates the user interface: ui/theme.tres, scenes/hud.tscn and scenes/main.tscn.

Run from the project folder (where project.godot is):  python3 tools/make_ui.py
(Edit this file, not the generated files, then run it again. The scripts that drive
these scenes are scripts/hud.gd, scripts/main.gd and scripts/settings_panel.gd.)

Fonts: Lilita One (headings) and Nunito (text), both SIL Open Font License, see CREDITS.md.
Icons: ui/icons/*.svg, drawn for this game.
"""

# --- Colors ---------------------------------------------------------------------------------------------
TEXT = (0.95, 0.93, 0.87)
DIM = (0.66, 0.71, 0.8)
AMBER = (1.0, 0.8, 0.42)
AMBER_LIGHT = (1.0, 0.88, 0.64)
INK = (0.04, 0.06, 0.1)
OUTLINE = (0.02, 0.03, 0.06)
DANGER = (1.0, 0.42, 0.35)
MONEY = (0.56, 0.9, 0.54)
OIL = (1.0, 0.65, 0.17)
GLASS = (0.56, 0.83, 1.0)

NUNITO = "res://assets/fonts/Nunito/Nunito-Variable.ttf"
LILITA = "res://assets/fonts/Lilita_One/LilitaOne-Regular.ttf"
WGHT = 2003265652  # the OpenType tag "wght" (font weight) as a number


def fmt(x):
    if isinstance(x, str):
        return x
    if isinstance(x, bool):
        return "true" if x else "false"
    s = ("%.4f" % x).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def col(c, a=1.0):
    if len(c) == 4:
        c, a = c[:3], c[3]
    return "Color(%s, %s, %s, %s)" % (fmt(c[0]), fmt(c[1]), fmt(c[2]), fmt(a))


def v2(x, y):
    return "Vector2(%s, %s)" % (fmt(x), fmt(y))


def q(text):
    return '"%s"' % text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


class Doc:
    """Collects resources and nodes and writes a .tscn or .tres file."""

    def __init__(self):
        self.ext, self.subs, self.nodes, self.cache = [], [], [], {}
        self.n = 0

    def ext_res(self, kind, path):
        if path not in self.cache:
            rid = "%d_%s" % (len(self.ext) + 1, path.split("/")[-1].split(".")[0].lower())
            self.ext.append((kind, path, rid))
            self.cache[path] = 'ExtResource("%s")' % rid
        return self.cache[path]

    def sub(self, kind, **props):
        self.n += 1
        sid = "%s_%d" % (kind.lower(), self.n)
        lines = ['[sub_resource type="%s" id="%s"]' % (kind, sid)]
        lines += ["%s = %s" % (k.replace("__", "/"), fmt(v)) for k, v in props.items()]
        self.subs.append("\n".join(lines))
        return 'SubResource("%s")' % sid

    def node(self, name, kind, parent=".", unique=False, **props):
        header = '[node name="%s" type="%s"' % (name, kind)
        if parent is not None:
            header += ' parent="%s"' % parent
        lines = [header + "]"]
        if unique:
            lines.append("unique_name_in_owner = true")
        lines += ["%s = %s" % (k.replace("__", "/"), fmt(v)) for k, v in props.items()]
        self.nodes.append("\n".join(lines))
        return name if parent in (None, ".") else parent + "/" + name

    def write(self, path, header):
        out = [header % (len(self.ext) + len(self.subs) + 1), ""]
        out += ['[ext_resource type="%s" path="%s" id="%s"]' % e for e in self.ext]
        out.append("")
        for block in self.subs + self.nodes:
            out += [block, ""]
        open(path, "w").write("\n".join(out))
        print("wrote", path)


def box(doc, bg, radius=12, border=0, border_color=(1, 1, 1, 0.08), margin=(16, 12), shadow=0, bottom=None,
        expand=0):
    props = {"bg_color": col(bg)}
    for side in ("left", "top", "right", "bottom"):
        props["border_width_" + side] = border
    if bottom is not None:
        props["border_width_bottom"] = bottom
    if border or bottom:
        props["border_color"] = col(border_color)
    for corner in ("top_left", "top_right", "bottom_right", "bottom_left"):
        props["corner_radius_" + corner] = radius
    props["content_margin_left"] = props["content_margin_right"] = float(margin[0])
    props["content_margin_top"] = props["content_margin_bottom"] = float(margin[1])
    if shadow:
        props["shadow_color"] = col((0, 0, 0, 0.35))
        props["shadow_size"] = shadow
        props["shadow_offset"] = v2(0, 3)
    if expand:
        for side in ("left", "top", "right", "bottom"):
            props["expand_margin_" + side] = float(expand)
    return doc.sub("StyleBoxFlat", **props)


# =========================================================================================================
# Theme
# =========================================================================================================
t = Doc()
nunito = t.ext_res("FontFile", NUNITO)
lilita = t.ext_res("FontFile", LILITA)
grabber = t.ext_res("Texture2D", "res://ui/icons/grabber.svg")
grabber_hover = t.ext_res("Texture2D", "res://ui/icons/grabber_hover.svg")


def weight(w):
    return t.sub("FontVariation", base_font=nunito, variation_opentype="{\n%d: %d\n}" % (WGHT, w))


body, bold, black = weight(600), weight(800), weight(900)
theme = {"default_font": body, "default_font_size": 18}


def put(kind, **items):
    for k, v in items.items():
        theme["%s/%s" % (kind, k.replace("__", "/"))] = v


def variation(name, base, **items):
    theme["%s/base_type" % name] = '&"%s"' % base
    put(name, **items)


empty = t.sub("StyleBoxEmpty")
panel = box(t, (*INK, 0.86), radius=16, border=1, margin=(22, 18), shadow=10)
put("Panel", styles__panel=panel)
put("PanelContainer", styles__panel=panel)
put("PopupPanel", styles__panel=panel)
put("TooltipPanel", styles__panel=box(t, (*INK, 0.95), radius=8, border=1, margin=(10, 6)))
put("TooltipLabel", colors__font_color=col(TEXT))
put("Label", colors__font_color=col(TEXT), colors__font_outline_color=col(OUTLINE), constants__outline_size=0)
put("RichTextLabel", colors__default_color=col(TEXT), colors__font_outline_color=col(OUTLINE),
    fonts__normal_font=body, fonts__bold_font=black, font_sizes__normal_font_size=18,
    font_sizes__bold_font_size=17, constants__text_highlight_h_padding=1, constants__text_highlight_v_padding=2,
    constants__outline_size=0)

# Buttons
btn = dict(normal=((0.15, 0.19, 0.29, 0.95), (1, 1, 1, 0.06)), hover=((0.21, 0.27, 0.4, 1), (1, 0.85, 0.55, 0.45)),
           pressed=((0.1, 0.13, 0.2, 1), AMBER), disabled=((0.15, 0.17, 0.22, 0.5), (1, 1, 1, 0.03)))
put("Button", fonts__font=bold, font_sizes__font_size=18, constants__h_separation=10,
    colors__font_color=col(TEXT), colors__font_hover_color=col((1, 1, 1)), colors__font_pressed_color=col(AMBER),
    colors__font_focus_color=col(TEXT), colors__font_hover_pressed_color=col(AMBER_LIGHT),
    colors__font_disabled_color=col((*DIM, 0.45)), colors__icon_normal_color=col(TEXT),
    styles__focus=box(t, (0, 0, 0, 0), radius=12, border=2, border_color=(*AMBER, 0.8), expand=2),
    **{"styles__" + k: box(t, bg, radius=12, border=2, border_color=bc, margin=(18, 9)) for k, (bg, bc) in btn.items()})
flat = dict(normal=(0, 0, 0, 0), hover=(1, 1, 1, 0.07), pressed=(1, 1, 1, 0.12), disabled=(0, 0, 0, 0))
put("CheckButton", fonts__font=bold, colors__font_color=col(TEXT), colors__font_hover_color=col((1, 1, 1)),
    colors__font_pressed_color=col(TEXT), colors__font_hover_pressed_color=col((1, 1, 1)),
    **{"styles__" + k: box(t, c, radius=10, margin=(8, 6)) for k, c in flat.items()}, styles__focus=empty)
variation("FlatButton", "Button", colors__font_color=col(DIM), colors__font_hover_color=col(TEXT),
          **{"styles__" + k: box(t, c, radius=10, margin=(14, 8)) for k, c in flat.items()})
primary = dict(normal=(AMBER, (1, 0.93, 0.75)), hover=(AMBER_LIGHT, (1, 1, 1)),
               pressed=((0.86, 0.64, 0.28), (0.7, 0.5, 0.2)), disabled=((0.45, 0.4, 0.33, 0.6), (0, 0, 0, 0)))
dark_text = (0.17, 0.1, 0.03)
variation("PrimaryButton", "Button", fonts__font=lilita, font_sizes__font_size=26,
          colors__font_color=col(dark_text), colors__font_hover_color=col(dark_text),
          colors__font_pressed_color=col(dark_text), colors__font_focus_color=col(dark_text),
          colors__font_hover_pressed_color=col(dark_text), colors__font_disabled_color=col((*dark_text, 0.6)),
          **{"styles__" + k: box(t, bg, radius=14, border=0, bottom=4, border_color=(*bc[:3], 0.9) if len(bc) == 3 else bc,
                                 margin=(20, 10)) for k, (bg, bc) in primary.items()})
danger = dict(normal=((0.45, 0.11, 0.09, 0.95), (1, 0.5, 0.4, 0.3)), hover=((0.62, 0.15, 0.12, 1), (1, 0.6, 0.5, 0.7)),
              pressed=((0.35, 0.08, 0.06, 1), DANGER), disabled=((0.3, 0.12, 0.1, 0.5), (0, 0, 0, 0)))
variation("DangerButton", "Button",
          **{"styles__" + k: box(t, bg, radius=12, border=2, border_color=bc, margin=(18, 9)) for k, (bg, bc) in danger.items()})
choice = dict(normal=((0.13, 0.17, 0.27, 0.96), (1, 1, 1, 0.08)), hover=((0.19, 0.25, 0.38, 1), (*AMBER, 0.7)),
              pressed=((0.1, 0.13, 0.2, 1), AMBER), disabled=((0.15, 0.17, 0.22, 0.5), (1, 1, 1, 0.03)))
variation("ChoiceButton", "Button",
          **{"styles__" + k: box(t, bg, radius=14, border=2, border_color=bc, margin=(10, 10)) for k, (bg, bc) in choice.items()})
variation("ChoicePrimary", "Button",
          **{"styles__" + k: box(t, bg, radius=14, border=0, bottom=4, border_color=(*bc[:3], 0.9) if len(bc) == 3 else bc,
                                 margin=(10, 10)) for k, (bg, bc) in primary.items()})
variation("ListButton", "Button", fonts__font=body, font_sizes__font_size=17,
          **{"styles__" + k: box(t, bg, radius=10, border=1, border_color=bc, margin=(12, 7)) for k, (bg, bc) in btn.items()})
variation("Swatch", "Button",
          styles__normal=box(t, (1, 1, 1), radius=14, border=3, border_color=(0, 0, 0, 0.35), margin=(0, 0)),
          styles__hover=box(t, (1, 1, 1), radius=14, border=3, border_color=(1, 1, 1, 0.8), margin=(0, 0)),
          styles__pressed=box(t, (1, 1, 1), radius=14, border=3, border_color=AMBER, margin=(0, 0)),
          styles__focus=empty)

# Tabs (the settings) and drop-down lists
tab = lambda bg, border: box(t, bg, radius=10, border=2 if border else 0, border_color=border or (0, 0, 0, 0),
                             margin=(14, 6))
put("TabContainer", fonts__font=bold, font_sizes__font_size=16, colors__font_selected_color=col(AMBER),
    colors__font_hovered_color=col((1, 1, 1)), colors__font_unselected_color=col(DIM),
    colors__font_disabled_color=col((*DIM, 0.4)), constants__side_margin=0,
    styles__tab_selected=tab((0.15, 0.19, 0.29, 0.95), (*AMBER, 0.7)),
    styles__tab_hovered=tab((0.12, 0.15, 0.23, 0.9), None),
    styles__tab_unselected=tab((0.06, 0.08, 0.13, 0.7), None),
    styles__tab_disabled=tab((0.06, 0.08, 0.13, 0.4), None),
    styles__tab_focus=box(t, (0, 0, 0, 0), radius=10, border=2, border_color=(*AMBER, 0.8), margin=(14, 6)),
    styles__panel=box(t, (0.02, 0.03, 0.06, 0.45), radius=12, border=1, margin=(14, 12)),
    styles__tabbar_background=empty)
put("PopupMenu", fonts__font=body, font_sizes__font_size=17, colors__font_color=col(TEXT),
    colors__font_hover_color=col((1, 1, 1)), colors__font_separator_color=col(DIM),
    styles__panel=box(t, (*INK, 0.97), radius=10, border=1, margin=(8, 8)),
    styles__hover=box(t, (0.21, 0.27, 0.4, 1), radius=8, margin=(8, 4)))

# Text input
put("LineEdit", fonts__font=body, font_sizes__font_size=18, colors__font_color=col(TEXT),
    colors__font_placeholder_color=col((*DIM, 0.6)), colors__caret_color=col(AMBER),
    colors__selection_color=col((*AMBER, 0.35)), colors__font_selected_color=col((1, 1, 1)),
    styles__normal=box(t, (0.02, 0.03, 0.06, 0.75), radius=10, border=2, border_color=(1, 1, 1, 0.08), margin=(12, 8)),
    styles__read_only=box(t, (0.02, 0.03, 0.06, 0.4), radius=10, margin=(12, 8)),
    styles__focus=box(t, (0, 0, 0, 0), radius=10, border=2, border_color=AMBER, margin=(12, 8)))

# Bars and sliders
put("ProgressBar", styles__background=box(t, (0.01, 0.02, 0.04, 0.75), radius=7, border=1, border_color=(1, 1, 1, 0.07), margin=(0, 0)),
    styles__fill=box(t, AMBER, radius=7, margin=(0, 0)), colors__font_color=col(TEXT), fonts__font=bold, font_sizes__font_size=12)
put("HSlider", styles__slider=box(t, (0.01, 0.02, 0.04, 0.85), radius=4, margin=(0, 3)),
    styles__grabber_area=box(t, AMBER, radius=4, margin=(0, 3)),
    styles__grabber_area_highlight=box(t, AMBER_LIGHT, radius=4, margin=(0, 3)),
    icons__grabber=grabber, icons__grabber_highlight=grabber_hover)
put("HSeparator", constants__separation=14,
    styles__separator=t.sub("StyleBoxLine", color=col((1, 1, 1, 0.1)), thickness=2))
scroll = box(t, (0, 0, 0, 0.25), radius=5, margin=(4, 4))
put("VScrollBar", styles__scroll=scroll, styles__grabber=box(t, (*AMBER, 0.6), radius=5, margin=(4, 4)),
    styles__grabber_highlight=box(t, AMBER, radius=5, margin=(4, 4)),
    styles__grabber_pressed=box(t, AMBER_LIGHT, radius=5, margin=(4, 4)))

# Labels
variation("HeaderLarge", "Label", fonts__font=lilita, font_sizes__font_size=76, colors__font_color=col(AMBER),
          colors__font_outline_color=col((0.07, 0.03, 0.08)), constants__outline_size=16,
          colors__font_shadow_color=col((0, 0, 0, 0.45)), constants__shadow_offset_y=6, constants__shadow_offset_x=0,
          constants__line_spacing=-14)
variation("HeaderMedium", "Label", fonts__font=lilita, font_sizes__font_size=34, colors__font_color=col(AMBER),
          colors__font_outline_color=col((0.07, 0.03, 0.08)), constants__outline_size=8)
variation("HeaderSmall", "Label", fonts__font=black, font_sizes__font_size=14, colors__font_color=col(AMBER))
variation("Caption", "Label", fonts__font=body, font_sizes__font_size=15, colors__font_color=col(DIM))
variation("HudLabel", "Label", fonts__font=bold, font_sizes__font_size=17, constants__outline_size=6)
variation("HudValue", "Label", fonts__font=black, font_sizes__font_size=38, colors__font_color=col((1, 1, 1)),
          constants__line_spacing=-8)
variation("HudTitle", "Label", fonts__font=lilita, font_sizes__font_size=50, colors__font_color=col(AMBER),
          colors__font_outline_color=col((0.07, 0.03, 0.08)), constants__outline_size=14,
          colors__font_shadow_color=col((0, 0, 0, 0.45)), constants__shadow_offset_y=4, constants__shadow_offset_x=0)
variation("HudSubtitle", "Label", fonts__font=bold, font_sizes__font_size=18, constants__outline_size=8)
variation("HudClock", "Label", fonts__font=black, font_sizes__font_size=22, colors__font_color=col((1, 1, 1)))
variation("KeyCap", "Label", fonts__font=black, font_sizes__font_size=15, colors__font_color=col((0.13, 0.09, 0.04)),
          styles__normal=box(t, (0.96, 0.91, 0.79), radius=7, bottom=3, border_color=(0.6, 0.52, 0.38), margin=(9, 2)))
variation("ChatLine", "RichTextLabel", styles__normal=box(t, (*INK, 0.62), radius=9, margin=(10, 4)),
          font_sizes__normal_font_size=15, font_sizes__bold_font_size=15)

# Panels
variation("HudPanel", "PanelContainer", styles__panel=box(t, (*INK, 0.72), radius=16, border=1, margin=(16, 12)))
variation("HudPanelSmall", "PanelContainer", styles__panel=box(t, (*INK, 0.55), radius=12, margin=(12, 8)))
variation("Card", "PanelContainer", styles__panel=box(t, (0.09, 0.12, 0.19, 0.94), radius=14, border=2,
                                                      border_color=(1, 1, 1, 0.07), margin=(16, 14), shadow=6))
variation("CardGlow", "PanelContainer", styles__panel=box(t, (0.16, 0.14, 0.12, 0.96), radius=14, border=2,
                                                          border_color=AMBER, margin=(16, 14), shadow=10))
variation("Pill", "PanelContainer", styles__panel=box(t, (*INK, 0.78), radius=22, margin=(18, 7)))
variation("AlertPill", "PanelContainer", styles__panel=box(t, (0.55, 0.09, 0.06, 0.9), radius=22, border=2,
                                                           border_color=(1, 0.55, 0.45, 0.9), margin=(22, 8), shadow=8))

lines = []
for k, v in theme.items():
    lines.append("%s = %s" % (k, fmt(v)))
t.subs.append("[resource]\n" + "\n".join(lines))
t.write("ui/theme.tres", '[gd_resource type="Theme" load_steps=%d format=3]')


# =========================================================================================================
# HUD
# =========================================================================================================
def full_rect():
    return dict(anchors_preset=15, anchor_right=1.0, anchor_bottom=1.0, grow_horizontal=2, grow_vertical=2)


def anchor(x, y, left, top, right, bottom, grow_h=1, grow_v=1):
    """Anchor all four sides to one point of the parent (x, y from 0 to 1) and offset from it."""
    props = dict(layout_mode=1, anchor_left=x, anchor_top=y, anchor_right=x, anchor_bottom=y,
                 offset_left=float(left), offset_top=float(top), offset_right=float(right), offset_bottom=float(bottom))
    if grow_h != 1:
        props["grow_horizontal"] = grow_h
    if grow_v != 1:
        props["grow_vertical"] = grow_v
    return props


IN = dict(layout_mode=2)  # "inside a container"
IGNORE = 2  # mouse_filter: let clicks through


def icon(doc, name, parent, svg, size, **props):
    return doc.node(name, "TextureRect", parent, texture=doc.ext_res("Texture2D", "res://ui/icons/%s.svg" % svg),
                    custom_minimum_size=v2(size, size), expand_mode=1, stretch_mode=5, mouse_filter=IGNORE,
                    size_flags_vertical=4, **IN, **props)


def bar(doc, name, parent, color, height, unique=True):
    return doc.node(name, "ProgressBar", parent, unique=unique, custom_minimum_size=v2(0, height),
                    theme_override_styles__fill=box(doc, color, radius=7, margin=(0, 0)),
                    max_value=100.0, value=60.0, show_percentage=False, mouse_filter=IGNORE, **IN)


def spacer(doc, parent):
    doc.node("Spacer", "Control", parent, size_flags_horizontal=3, mouse_filter=IGNORE, **IN)


h = Doc()
HUD_SCRIPT = h.ext_res("Script", "res://scripts/hud.gd")
SETTINGS_SCRIPT = h.ext_res("Script", "res://scripts/settings_panel.gd")
h.node("HUD", "CanvasLayer", None, script=HUD_SCRIPT)
root = h.node("Root", "Control", layout_mode=3, mouse_filter=IGNORE, **full_rect())

h.node("Crosshair", "TextureRect", root, unique=True,
       texture=h.ext_res("Texture2D", "res://ui/icons/crosshair.svg"), expand_mode=1, stretch_mode=5,
       mouse_filter=IGNORE, modulate=col((1, 1, 1, 0.7)), **anchor(0.5, 0.5, -6, -6, 6, 6, 2, 2))

# Top left: a small clock. Money and wrecks only show while you hold the status key (or when they change).
card = h.node("NightCard", "PanelContainer", root, theme_type_variation='&"HudPanelSmall"',
              custom_minimum_size=v2(196, 0), mouse_filter=IGNORE, **anchor(0, 0, 16, 16, 212, 16))
v = h.node("VBox", "VBoxContainer", card, theme_override_constants__separation=4, **IN)
row = h.node("TitleRow", "HBoxContainer", v, theme_override_constants__separation=7, **IN)
icon(h, "Moon", row, "moon", 16)
h.node("ClockLabel", "Label", row, unique=True, theme_type_variation='&"HudClock"', text=q("10:00 PM"), **IN)
spacer(h, row)
h.node("NightLabel", "Label", row, unique=True, theme_type_variation='&"Caption"',
       theme_override_font_sizes__font_size=13, text=q("night 1/7"), **IN)
bar(h, "NightBar", v, (0.55, 0.65, 0.95), 4)
row = h.node("DetailsRow", "HBoxContainer", v, unique=True, theme_override_constants__separation=6, **IN)
icon(h, "Coin", row, "coin", 16)
h.node("MoneyLabel", "Label", row, unique=True, theme_type_variation='&"HudLabel"',
       theme_override_colors__font_color=col(MONEY), theme_override_font_sizes__font_size=16, text=q("$0"), **IN)
spacer(h, row)
h.node("WrecksCaption", "Label", row, theme_type_variation='&"Caption"', theme_override_font_sizes__font_size=13,
       text=q("wrecks"), **IN)
h.node("WreckIcons", "HBoxContainer", row, unique=True, theme_override_constants__separation=2, **IN)

# Under it, in the lobby only (host): the addresses friends can join with.
card = h.node("InviteCard", "PanelContainer", root, unique=True, theme_type_variation='&"HudPanelSmall"', visible=False,
              custom_minimum_size=v2(196, 0), mouse_filter=IGNORE, **anchor(0, 0, 16, 112, 212, 112))
v = h.node("VBox", "VBoxContainer", card, theme_override_constants__separation=3, **IN)
row = h.node("TitleRow", "HBoxContainer", v, theme_override_constants__separation=7, **IN)
icon(h, "Icon", row, "host", 15, modulate=col(AMBER))
h.node("Title", "Label", row, theme_type_variation='&"HeaderSmall"', theme_override_font_sizes__font_size=13,
       text=q("INVITE FRIENDS"), **IN)
h.node("InviteLines", "VBoxContainer", v, unique=True, theme_override_constants__separation=1, **IN)
h.node("InviteHint", "RichTextLabel", v, unique=True, bbcode_enabled=True, fit_content=True, autowrap_mode=0,
       scroll_active=False, mouse_filter=IGNORE, theme_override_font_sizes__normal_font_size=13,
       theme_override_font_sizes__bold_font_size=13, text=q("[Esc] copy the address"), **IN)

# Top right: the crew. Hidden during the night unless you hold the status key; while hidden,
# only the names of people who are talking show up here.
card = h.node("CrewCard", "PanelContainer", root, unique=True, theme_type_variation='&"HudPanelSmall"',
              custom_minimum_size=v2(170, 0), mouse_filter=IGNORE, **anchor(1, 0, -186, 16, -16, 16, 0))
v = h.node("VBox", "VBoxContainer", card, theme_override_constants__separation=4, **IN)
row = h.node("CrewTitle", "HBoxContainer", v, unique=True, theme_override_constants__separation=7, **IN)
icon(h, "Keeper", row, "keeper", 15, modulate=col(AMBER))
h.node("Title", "Label", row, theme_type_variation='&"HeaderSmall"', theme_override_font_sizes__font_size=15,
       text=q("CREW"), **IN)
spacer(h, row)
h.node("CrewCount", "Label", row, unique=True, theme_type_variation='&"Caption"', theme_override_font_sizes__font_size=13,
       text=q("1 / 8"), **IN)
h.node("CrewList", "VBoxContainer", v, unique=True, theme_override_constants__separation=2, **IN)

# Bottom right: the lamp. Shows up near the lamp, when it runs low, when it changes, or on the status key.
card = h.node("LampCard", "PanelContainer", root, unique=True, theme_type_variation='&"HudPanelSmall"',
              custom_minimum_size=v2(220, 0), mouse_filter=IGNORE, **anchor(1, 1, -236, -16, -16, -16, 0, 0))
v = h.node("VBox", "VBoxContainer", card, theme_override_constants__separation=3, **IN)
for key, title, svg, color in (("Fuel", "Lamp oil", "oil", OIL), ("Glass", "Lamp glass", "glass", GLASS)):
    row = h.node(key + "Row", "HBoxContainer", v, theme_override_constants__separation=6, **IN)
    icon(h, "Icon", row, svg, 15)
    h.node("Title", "Label", row, theme_type_variation='&"HudLabel"', theme_override_font_sizes__font_size=14,
           text=q(title), **IN)
    spacer(h, row)
    h.node(key + "Value", "Label", row, unique=True, theme_type_variation='&"HudLabel"',
           theme_override_font_sizes__font_size=14, text=q("100%"), **IN)
    bar(h, key + "Bar", v, color, 7)

# Warnings (top), what to do next (bottom), hints for what you look at (bottom).
pill = h.node("AlertPanel", "PanelContainer", root, unique=True, theme_type_variation='&"AlertPill"',
              mouse_filter=IGNORE, **anchor(0.5, 0, -150, 18, 150, 18, 2))
h.node("AlertLabel", "Label", pill, unique=True, theme_type_variation='&"HudLabel"',
       theme_override_font_sizes__font_size=17, text=q("The lamp is out!"), horizontal_alignment=1, **IN)
# The boss night: the giant crab's push meter (top, under the warnings).
card = h.node("BossPanel", "PanelContainer", root, unique=True, theme_type_variation='&"HudPanel"', visible=False,
              mouse_filter=IGNORE, **anchor(0.5, 0, -230, 70, 230, 70, 2))
v = h.node("VBox", "VBoxContainer", card, theme_override_constants__separation=5, **IN)
row = h.node("TitleRow", "HBoxContainer", v, theme_override_constants__separation=8, **IN)
h.node("Title", "Label", row, theme_type_variation='&"HeaderSmall"', theme_override_colors__font_color=col(DANGER),
       text=q("THE GIANT CRAB"), **IN)
spacer(h, row)
h.node("BossKnockoffs", "Label", row, unique=True, theme_type_variation='&"Caption"', text=q("pushed off 0 / 3"), **IN)
bar(h, "BossBar", v, DANGER, 14)
h.node("BossHint", "Label", v, unique=True, theme_type_variation='&"Caption"', horizontal_alignment=1,
       text=q("Whack it together to push it off the tower!"), **IN)
# Markers for places out at sea (supply buoys, wrecks). hud.gd fills this.
h.node("Waypoints", "Control", root, unique=True, mouse_filter=IGNORE, layout_mode=1, **full_rect())
pill = h.node("PhasePanel", "PanelContainer", root, unique=True, theme_type_variation='&"Pill"',
              mouse_filter=IGNORE, **anchor(0.5, 1, -150, -132, 150, -132, 2, 0))
h.node("PhaseLabel", "RichTextLabel", pill, unique=True, bbcode_enabled=True, fit_content=True, autowrap_mode=0,
       scroll_active=False, mouse_filter=IGNORE, text=q("Press [R] to start the night"), **IN)
pill = h.node("HintPanel", "PanelContainer", root, unique=True, theme_type_variation='&"Pill"',
              mouse_filter=IGNORE, **anchor(0.5, 1, -150, -78, 150, -78, 2, 0))
h.node("HintLabel", "RichTextLabel", pill, unique=True, bbcode_enabled=True, fit_content=True, autowrap_mode=0,
       scroll_active=False, mouse_filter=IGNORE, text=q("[LMB] Grab Oil Can"), **IN)

# Big announcements ("NIGHT 2", "SHIP LOST").
ban = h.node("Banner", "VBoxContainer", root, unique=True, mouse_filter=IGNORE,
             theme_override_constants__separation=0, **anchor(0.5, 0.24, -460, -50, 460, 50, 2, 2))
h.node("BannerTitle", "Label", ban, unique=True, theme_type_variation='&"HudTitle"', text=q("NIGHT 1"),
       horizontal_alignment=1, **IN)
h.node("BannerSubtitle", "Label", ban, unique=True, theme_type_variation='&"HudSubtitle"',
       text=q("Keep the light burning until dawn."), horizontal_alignment=1, autowrap_mode=3, **IN)

# The dawn shop: three cards.
shop = h.node("ShopPanel", "VBoxContainer", root, unique=True, mouse_filter=IGNORE,
              theme_override_constants__separation=12, **anchor(0.5, 0.56, -420, -130, 420, 130, 2, 2))
row = h.node("Header", "HBoxContainer", shop, alignment=1, theme_override_constants__separation=14, **IN)
h.node("ShopTitle", "Label", row, theme_type_variation='&"HeaderMedium"', text=q("DAWN SHOP"),
       theme_override_font_sizes__font_size=40, theme_override_constants__outline_size=12, **IN)
chip = h.node("MoneyChip", "PanelContainer", row, theme_type_variation='&"Pill"', size_flags_vertical=4,
              mouse_filter=IGNORE, **IN)
crow = h.node("Row", "HBoxContainer", chip, theme_override_constants__separation=6, **IN)
icon(h, "Coin", crow, "coin", 22)
h.node("ShopMoney", "Label", crow, unique=True, theme_type_variation='&"HudLabel"',
       theme_override_colors__font_color=col(MONEY), theme_override_font_sizes__font_size=20,
       text=q("$0 to spend"), **IN)
cards = h.node("Cards", "HBoxContainer", shop, alignment=1, theme_override_constants__separation=14, **IN)
for i in (1, 2, 3):
    c = h.node("Card%d" % i, "PanelContainer", cards, unique=True, theme_type_variation='&"Card"',
               custom_minimum_size=v2(262, 170), mouse_filter=IGNORE, **IN)
    cv = h.node("VBox", "VBoxContainer", c, theme_override_constants__separation=6, **IN)
    top = h.node("Top", "HBoxContainer", cv, theme_override_constants__separation=10, **IN)
    h.node("Key", "Label", top, theme_type_variation='&"KeyCap"', text=q(str(i)), size_flags_vertical=4, **IN)
    h.node("Name", "Label", top, theme_type_variation='&"HudLabel"', theme_override_font_sizes__font_size=19,
           size_flags_horizontal=3, text=q("Upgrade"), autowrap_mode=3, **IN)
    h.node("Text", "Label", cv, theme_type_variation='&"Caption"', size_flags_vertical=3, autowrap_mode=3,
           custom_minimum_size=v2(230, 0), text=q("What it does."), **IN)
    prow = h.node("PriceRow", "HBoxContainer", cv, theme_override_constants__separation=6, **IN)
    icon(h, "Coin", prow, "coin", 18)
    h.node("Price", "Label", prow, theme_type_variation='&"HudLabel"', text=q("$100"), **IN)
    spacer(h, prow)
    h.node("Status", "Label", prow, theme_type_variation='&"Caption"', text=q("press %d to buy" % i), **IN)
h.node("ShopFooter", "Label", shop, theme_type_variation='&"Caption"', horizontal_alignment=1,
       theme_override_constants__outline_size=5, text=q("Anyone can buy. The money is shared by the whole crew."), **IN)

# Chat (bottom left).
chat = h.node("ChatBox", "VBoxContainer", root, mouse_filter=IGNORE, theme_override_constants__separation=4,
              alignment=2, **anchor(0, 1, 16, -300, 476, -16, 1, 0))
h.node("ChatLog", "VBoxContainer", chat, unique=True, mouse_filter=IGNORE, size_flags_vertical=10,
       theme_override_constants__separation=4, **IN)
h.node("ChatInput", "LineEdit", chat, unique=True, placeholder_text=q("Say something... (Enter to send, Esc to cancel)"),
       max_length=120, **IN)

# The end of the season (won, or fired): the season's totals and what each keeper did.
# hud.gd fills in the numbers and builds the crew table (crew_stats.gd has the titles).
res = h.node("SeasonResults", "ColorRect", root, unique=True, visible=False, color=col((0.01, 0.02, 0.04, 0.55)),
             layout_mode=1, **full_rect())
cc = h.node("Center", "CenterContainer", res, layout_mode=1, **full_rect())
p = h.node("Panel", "PanelContainer", cc, custom_minimum_size=v2(1040, 0), **IN)
v = h.node("VBox", "VBoxContainer", p, theme_override_constants__separation=12, **IN)
row = h.node("TitleRow", "HBoxContainer", v, theme_override_constants__separation=14, **IN)
icon(h, "Icon", row, "lighthouse", 34, modulate=col(AMBER))
h.node("ResultsTitle", "Label", row, unique=True, theme_type_variation='&"HeaderMedium"', text=q("SEASON WON"), **IN)
h.node("ResultsNote", "Label", row, unique=True, theme_type_variation='&"Caption"', size_flags_horizontal=3,
       size_flags_vertical=4, horizontal_alignment=2, autowrap_mode=3,
       text=q("You kept the light burning for all 7 nights."), **IN)
tiles = h.node("Tiles", "HBoxContainer", v, theme_override_constants__separation=10, **IN)
for key, title, svg, color in (("Nights", "nights kept", "moon", None), ("Saved", "ships saved", "ship", MONEY),
                               ("Wrecks", "ships wrecked", "ship", DANGER), ("Money", "money earned", "coin", None),
                               ("Crab", "the giant crab", "crab", AMBER)):
    t = h.node(key + "Tile", "PanelContainer", tiles, theme_type_variation='&"Card"', size_flags_horizontal=3, **IN)
    tv = h.node("VBox", "VBoxContainer", t, theme_override_constants__separation=0, **IN)
    trow = h.node("Row", "HBoxContainer", tv, theme_override_constants__separation=6, **IN)
    icon(h, "Icon", trow, svg, 16, **({"modulate": col(color)} if color else {}))
    h.node("Caption", "Label", trow, theme_type_variation='&"Caption"', theme_override_font_sizes__font_size=14,
           text=q(title), **IN)
    h.node("Result" + key, "Label", tv, unique=True, theme_type_variation='&"HudValue"',
           theme_override_font_sizes__font_size=30, text=q("0"), **IN)
h.node("CrewTitle", "Label", v, theme_type_variation='&"HeaderSmall"', text=q("THE CREW"), **IN)
sc = h.node("ResultsScroll", "ScrollContainer", v, unique=True, horizontal_scroll_mode=0,
            custom_minimum_size=v2(0, 120), **IN)
h.node("ResultsGrid", "GridContainer", sc, unique=True, size_flags_horizontal=3, columns=11,
       theme_override_constants__h_separation=10, theme_override_constants__v_separation=8, **IN)
h.node("Sep", "HSeparator", v, **IN)
row = h.node("Buttons", "HBoxContainer", v, theme_override_constants__separation=12, **IN)
h.node("ResultsHint", "RichTextLabel", row, unique=True, bbcode_enabled=True, fit_content=True, autowrap_mode=3,
       scroll_active=False, size_flags_horizontal=3, size_flags_vertical=4, mouse_filter=IGNORE,
       text=q("Waiting for the host to start a new season..."), **IN)
h.node("LookAroundButton", "Button", row, unique=True, custom_minimum_size=v2(200, 52), text=q("Look around"), **IN)
h.node("NewSeasonButton", "Button", row, unique=True, theme_type_variation='&"PrimaryButton"',
       custom_minimum_size=v2(280, 52), text=q("Start a new season"), **IN)

# Pause menu.
pm = h.node("PauseMenu", "ColorRect", root, unique=True, color=col((0.01, 0.02, 0.04, 0.6)), layout_mode=1, **full_rect())
cc = h.node("Center", "CenterContainer", pm, layout_mode=1, **full_rect())
p = h.node("Panel", "PanelContainer", cc, custom_minimum_size=v2(1000, 0), **IN)
v = h.node("VBox", "VBoxContainer", p, theme_override_constants__separation=14, **IN)
row = h.node("TitleRow", "HBoxContainer", v, theme_override_constants__separation=14, **IN)
h.node("Title", "Label", row, theme_type_variation='&"HeaderMedium"', text=q("PAUSED"), **IN)
h.node("Note", "Label", row, theme_type_variation='&"Caption"', size_flags_horizontal=3, size_flags_vertical=4,
       horizontal_alignment=2, text=q("The night goes on for everyone else!"), **IN)
cols = h.node("Columns", "HBoxContainer", v, theme_override_constants__separation=28, **IN)
tabs = h.node("Tabs", "TabContainer", cols, unique=True, size_flags_horizontal=3, custom_minimum_size=v2(0, 440), **IN)
# The crew: everyone's voice volume, mute, and (host) remove. Under it, how friends join.
crew = h.node("Crew", "VBoxContainer", tabs, theme_override_constants__separation=10, **IN)
sc = h.node("Scroll", "ScrollContainer", crew, custom_minimum_size=v2(0, 210), size_flags_vertical=3, horizontal_scroll_mode=0, **IN)
h.node("PauseCrew", "VBoxContainer", sc, unique=True, size_flags_horizontal=3, theme_override_constants__separation=6, **IN)
h.node("Sep", "HSeparator", crew, **IN)
h.node("InviteTitle", "Label", crew, theme_type_variation='&"HeaderSmall"', text=q("INVITE FRIENDS"), **IN)
h.node("PauseInvite", "VBoxContainer", crew, unique=True, theme_override_constants__separation=6, **IN)
sc = h.node("How to play", "ScrollContainer", tabs, horizontal_scroll_mode=0, **IN)  # (the tab title; the settings have "Controls")
h.node("ControlsGrid", "GridContainer", sc, unique=True, columns=2, theme_override_constants__h_separation=12,
       theme_override_constants__v_separation=7, size_flags_horizontal=3, **IN)
right = h.node("Settings", "VBoxContainer", cols, custom_minimum_size=v2(440, 0), theme_override_constants__separation=10, **IN)
h.node("Title", "Label", right, theme_type_variation='&"HeaderSmall"', text=q("SETTINGS"), **IN)
h.node("SettingsPanel", "VBoxContainer", right, script=SETTINGS_SCRIPT, size_flags_vertical=3, **IN)
h.node("Sep", "HSeparator", v, **IN)
row = h.node("Buttons", "HBoxContainer", v, theme_override_constants__separation=12, **IN)
h.node("ResumeButton", "Button", row, unique=True, theme_type_variation='&"PrimaryButton"', size_flags_horizontal=3,
       custom_minimum_size=v2(0, 52), text=q("Back to the night"), **IN)
h.node("LeaveButton", "Button", row, unique=True, theme_type_variation='&"DangerButton"',
       custom_minimum_size=v2(220, 52), text=q("Leave the game"), **IN)

h.write("scenes/hud.tscn", "[gd_scene load_steps=%d format=3]")


# =========================================================================================================
# Main menu
# =========================================================================================================
m = Doc()
MAIN_SCRIPT = m.ext_res("Script", "res://scripts/main.gd")
BACKDROP_SCRIPT = m.ext_res("Script", "res://scripts/menu_backdrop.gd")
SETTINGS_SCRIPT = m.ext_res("Script", "res://scripts/settings_panel.gd")
m.node("Main", "Node", None, script=MAIN_SCRIPT)
m.node("Level", "Node")
m.node("LevelSpawner", "MultiplayerSpawner", _spawnable_scenes='PackedStringArray("res://scenes/game.tscn")',
       spawn_path='NodePath("../Level")', spawn_limit=1)
m.node("Backdrop", "Node3D", script=BACKDROP_SCRIPT)
m.node("Menu", "CanvasLayer")
root = m.node("Root", "Control", "Menu", layout_mode=3, **full_rect())

# A dark fade on the left, so the menu is easy to read over the 3D island.
fade = m.sub("Gradient", offsets="PackedFloat32Array(0, 0.42, 0.75)",
             colors="PackedColorArray(0.02, 0.03, 0.06, 0.95, 0.02, 0.03, 0.06, 0.7, 0.02, 0.03, 0.06, 0)")
m.node("Fade", "TextureRect", root, texture=m.sub("GradientTexture2D", gradient=fade, width=256, height=4),
       expand_mode=1, mouse_filter=IGNORE, layout_mode=1, **full_rect())

side = m.node("Side", "MarginContainer", root, theme_override_constants__margin_left=64,
              theme_override_constants__margin_top=36, theme_override_constants__margin_bottom=28,
              layout_mode=1, anchors_preset=9, anchor_bottom=1.0, offset_right=600.0, grow_vertical=2)
v = m.node("VBox", "VBoxContainer", side, alignment=1, theme_override_constants__separation=14, **IN)
logo = m.node("Logo", "HBoxContainer", v, theme_override_constants__separation=16, **IN)
icon(m, "Icon", logo, "lighthouse", 120)
tv = m.node("Titles", "VBoxContainer", logo, alignment=1, theme_override_constants__separation=2, **IN)
m.node("Title", "Label", tv, theme_type_variation='&"HeaderLarge"', text=q("LIGHTHOUSE\nNIGHT"), **IN)
m.node("Tagline", "Label", v, theme_type_variation='&"Caption"', theme_override_font_sizes__font_size=17,
       text=q("Keep the light burning through the storm. Co-op for 1 to 8 keepers."), **IN)

card = m.node("Card", "PanelContainer", v, theme_type_variation='&"Card"', custom_minimum_size=v2(520, 0), **IN)
f = m.node("Form", "VBoxContainer", card, theme_override_constants__separation=10, **IN)
# Your keeper: a live preview (keeper_preview.gd, drawn by its own little 3D world) next to name and color.
keeper = m.node("KeeperRow", "HBoxContainer", f, theme_override_constants__separation=14, **IN)
frame = m.node("PreviewFrame", "PanelContainer", keeper, custom_minimum_size=v2(118, 138), mouse_filter=IGNORE,
               theme_override_styles__panel=box(m, (0.02, 0.03, 0.06, 0.55), radius=12, margin=(0, 0)), **IN)
m.node("Preview", "TextureRect", frame, unique=True, expand_mode=1, stretch_mode=5, mouse_filter=IGNORE, **IN)
vp = m.node("KeeperViewport", "SubViewport", keeper, unique=True, own_world_3d=True, transparent_bg=True,
            size="Vector2i(236, 276)", render_target_update_mode=4, msaa_3d=2)
m.node("KeeperPreview", "Node3D", vp, unique=True, script=m.ext_res("Script", "res://scripts/keeper_preview.gd"))
kf = m.node("KeeperForm", "VBoxContainer", keeper, size_flags_horizontal=3, alignment=1, theme_override_constants__separation=10, **IN)
m.node("YouLabel", "Label", kf, theme_type_variation='&"HeaderSmall"', text=q("YOUR KEEPER"), **IN)
row = m.node("YouRow", "HBoxContainer", kf, theme_override_constants__separation=10, **IN)
m.node("NameEdit", "LineEdit", row, unique=True, custom_minimum_size=v2(0, 44), size_flags_horizontal=3,
       placeholder_text=q("Your name"), max_length=16, **IN)
m.node("ColorButton", "ColorPickerButton", row, unique=True, custom_minimum_size=v2(56, 44), edit_alpha=False,
       tooltip_text=q("Pick any raincoat color"), **IN)
m.node("Swatches", "GridContainer", kf, unique=True, columns=4, theme_override_constants__h_separation=8,
       theme_override_constants__v_separation=8, **IN)
m.node("Sep", "HSeparator", f, **IN)
# Three big choices.
choices = m.node("Choices", "HBoxContainer", f, theme_override_constants__separation=10, **IN)
dark = (0.17, 0.1, 0.03)
for name, title, sub_text, svg, primary_tile in (("SoloButton", "Play Solo", "Just you and the storm", "solo", False),
                                                  ("HostButton", "Host a Game", "Friends join you", "host", True),
                                                  ("JoinButton", "Join a Game", "Play on a friend's island", "join", False)):
    b = m.node(name, "Button", choices, unique=True, theme_type_variation='&"%s"' % ("ChoicePrimary" if primary_tile else "ChoiceButton"),
               custom_minimum_size=v2(0, 104), size_flags_horizontal=3, **IN)
    tile = m.node("Tile", "VBoxContainer", b, alignment=1, mouse_filter=IGNORE, theme_override_constants__separation=2,
                  layout_mode=1, anchors_preset=15, anchor_right=1.0, anchor_bottom=1.0, offset_left=6.0, offset_top=6.0,
                  offset_right=-6.0, offset_bottom=-6.0, grow_horizontal=2, grow_vertical=2)
    icon(m, "Icon", tile, svg, 30, size_flags_horizontal=4, modulate=col(dark if primary_tile else AMBER))
    m.node("Title", "Label", tile, horizontal_alignment=1, mouse_filter=IGNORE, theme_override_fonts__font=m.ext_res("FontFile", LILITA),
           theme_override_font_sizes__font_size=22, theme_override_colors__font_color=col(dark if primary_tile else TEXT), text=q(title), **IN)
    m.node("Sub", "Label", tile, horizontal_alignment=1, autowrap_mode=3, mouse_filter=IGNORE, theme_type_variation='&"Caption"',
           theme_override_font_sizes__font_size=13, theme_override_colors__font_color=col((*dark, 0.8) if primary_tile else DIM),
           text=q(sub_text), **IN)
# A season saved at dawn (season_save.gd): Play Solo or Host continues it (or starts a new one).
saved = m.node("SavedRow", "HBoxContainer", f, unique=True, visible=False, alignment=1,
               theme_override_constants__separation=8, **IN)
icon(m, "Icon", saved, "recent", 16, modulate=col(AMBER))
m.node("SavedLabel", "Label", saved, unique=True, theme_type_variation='&"Caption"', theme_override_font_sizes__font_size=15,
       text=q("Saved season: night 4 of 7 is next"), **IN)
# Advanced: the port, the router and the local network (in a small window, so the menu keeps its size).
m.node("AdvancedButton", "Button", f, unique=True, theme_type_variation='&"FlatButton"', size_flags_horizontal=0,
       theme_override_font_sizes__font_size=15, text=q("Advanced: port, router, local network"), **IN)
m.node("StatusLabel", "Label", f, unique=True, horizontal_alignment=1, autowrap_mode=3,
       custom_minimum_size=v2(460, 0), **IN)

row = m.node("BottomRow", "HBoxContainer", v, theme_override_constants__separation=6, **IN)
m.node("SettingsButton", "Button", row, unique=True, theme_type_variation='&"FlatButton"', text=q("Settings"), **IN)
m.node("CreditsButton", "Button", row, unique=True, theme_type_variation='&"FlatButton"', text=q("Credits"), **IN)
m.node("HelpButton", "Button", row, unique=True, theme_type_variation='&"FlatButton"', text=q("How to play online"), **IN)
spacer(m, row)
m.node("QuitButton", "Button", row, unique=True, theme_type_variation='&"FlatButton"', text=q("Quit"), **IN)

m.node("Version", "Label", root, unique=True, theme_type_variation='&"Caption"', theme_override_font_sizes__font_size=13,
       text=q("Version 0.0.0  ·  made with Godot"), horizontal_alignment=2, mouse_filter=IGNORE,
       **anchor(1, 1, -420, -34, -18, -12, 0, 0))


def window(name, title, width):
    """A centered pop-up panel over a dark backdrop. Returns the path of its content box."""
    w = m.node(name, "ColorRect", root, unique=True, visible=False, color=col((0.01, 0.02, 0.04, 0.7)),
               layout_mode=1, **full_rect())
    c = m.node("Center", "CenterContainer", w, layout_mode=1, **full_rect())
    p = m.node("Panel", "PanelContainer", c, custom_minimum_size=v2(width, 0), **IN)
    box_ = m.node("VBox", "VBoxContainer", p, theme_override_constants__separation=14, **IN)
    m.node("Title", "Label", box_, theme_type_variation='&"HeaderMedium"', text=q(title), **IN)
    return box_


# Joining: type an address, or pick a game on the local network or one you joined before.
b = window("JoinWindow", "Join a game", 660)
row = m.node("AddressRow", "HBoxContainer", b, theme_override_constants__separation=10, **IN)
m.node("AddressEdit", "LineEdit", row, unique=True, custom_minimum_size=v2(0, 48), size_flags_horizontal=3,
       placeholder_text=q("Host's address, e.g. 192.168.1.20 or 203.0.113.5:7777"), **IN)
m.node("JoinAddressButton", "Button", row, unique=True, theme_type_variation='&"PrimaryButton"', custom_minimum_size=v2(130, 48),
       text=q("Join"), **IN)
m.node("AddressHint", "Label", b, theme_type_variation='&"Caption"', autowrap_mode=3, custom_minimum_size=v2(600, 0),
       text=q("The host finds the address in the game's pause menu, under Invite friends."), **IN)
m.node("Sep", "HSeparator", b, **IN)
for key, title, svg, height in (("Lan", "GAMES ON YOUR NETWORK", "wifi", 118), ("Recent", "RECENT", "recent", 96)):
    row = m.node(key + "Title", "HBoxContainer", b, theme_override_constants__separation=8, **IN)
    icon(m, "Icon", row, svg, 16, modulate=col(AMBER))
    m.node("Title", "Label", row, theme_type_variation='&"HeaderSmall"', text=q(title), **IN)
    spacer(m, row)
    if key == "Lan":
        m.node("LanSearching", "Label", row, unique=True, theme_type_variation='&"Caption"', text=q("looking..."), **IN)
    sc = m.node(key + "Scroll", "ScrollContainer", b, custom_minimum_size=v2(0, height), horizontal_scroll_mode=0, **IN)
    m.node(key + "List", "VBoxContainer", sc, unique=True, size_flags_horizontal=3, theme_override_constants__separation=6, **IN)
m.node("JoinStatus", "Label", b, unique=True, horizontal_alignment=1, autowrap_mode=3, custom_minimum_size=v2(600, 0), **IN)
m.node("CancelButton", "Button", b, unique=True, theme_type_variation='&"DangerButton"', custom_minimum_size=v2(0, 46),
       text=q("Stop joining"), **IN)
m.node("CloseButton", "Button", b, custom_minimum_size=v2(0, 46), text=q("Back"), **IN)

b = window("AdvancedWindow", "Advanced", 600)
row = m.node("PortRow", "HBoxContainer", b, theme_override_constants__separation=12, **IN)
m.node("PortLabel", "Label", row, text=q("Port"), **IN)
m.node("PortEdit", "SpinBox", row, unique=True, custom_minimum_size=v2(140, 44), min_value=1024.0,
       max_value=65535.0, value=7777.0, rounded=True, tooltip_text=q("The UDP port for hosting (and the default for joining)"), **IN)
m.node("PortHint", "Label", row, theme_type_variation='&"Caption"', size_flags_horizontal=3, autowrap_mode=3,
       text=q("UDP. Everyone uses 7777 unless the host picks another one."), **IN)
m.node("Sep", "HSeparator", b, **IN)
m.node("UpnpCheck", "CheckButton", b, unique=True, button_pressed=True,
       text=q("Open the port on my router automatically (UPnP)"), **IN)
m.node("UpnpHint", "Label", b, theme_type_variation='&"Caption"', autowrap_mode=3, custom_minimum_size=v2(540, 0),
       text=q("Lets friends join over the internet without changing router settings. Most home routers allow it."), **IN)
m.node("LanCheck", "CheckButton", b, unique=True, button_pressed=True,
       text=q("Show my game to players on the same Wi-Fi"), **IN)
m.node("LanHint", "Label", b, theme_type_variation='&"Caption"', autowrap_mode=3, custom_minimum_size=v2(540, 0),
       text=q("Your game appears by itself in their \"Games on your network\" list."), **IN)
m.node("CloseButton", "Button", b, theme_type_variation='&"PrimaryButton"', custom_minimum_size=v2(0, 50), text=q("Done"), **IN)

# Continue the saved season, or start a new one (opens from Play Solo / Host a Game when a season is saved).
b = window("SeasonWindow", "Your season", 560)
m.node("SeasonInfo", "Label", b, unique=True, autowrap_mode=3, custom_minimum_size=v2(500, 0),
       text=q("Night 4 of 7 is next."), **IN)
m.node("ContinueButton", "Button", b, unique=True, theme_type_variation='&"PrimaryButton"', custom_minimum_size=v2(0, 54),
       text=q("Continue the season"), **IN)
m.node("NewSeasonButton", "Button", b, unique=True, custom_minimum_size=v2(0, 46), text=q("Start a new season"), **IN)
m.node("NewSeasonHint", "Label", b, theme_type_variation='&"Caption"', autowrap_mode=3, custom_minimum_size=v2(500, 0),
       text=q("A new season replaces the saved one once it reaches its first dawn."), **IN)
m.node("CloseButton", "Button", b, theme_type_variation='&"FlatButton"', custom_minimum_size=v2(0, 40), text=q("Back"), **IN)

b = window("SettingsWindow", "Settings", 580)
m.node("SettingsPanel", "VBoxContainer", b, script=SETTINGS_SCRIPT, custom_minimum_size=v2(0, 420), **IN)
m.node("CloseButton", "Button", b, theme_type_variation='&"PrimaryButton"', custom_minimum_size=v2(0, 50), text=q("Done"), **IN)
b = window("CreditsWindow", "Credits", 760)
s = m.node("Scroll", "ScrollContainer", b, custom_minimum_size=v2(0, 420), horizontal_scroll_mode=0, **IN)
m.node("CreditsText", "RichTextLabel", s, unique=True, bbcode_enabled=True, fit_content=True,
       size_flags_horizontal=3, theme_override_font_sizes__normal_font_size=16, theme_override_font_sizes__bold_font_size=16, **IN)
m.node("CloseButton", "Button", b, theme_type_variation='&"PrimaryButton"', custom_minimum_size=v2(0, 50), text=q("Close"), **IN)
b = window("HelpWindow", "Playing online", 640)
m.node("Text", "Label", b, autowrap_mode=3, custom_minimum_size=v2(580, 0), text=q(
    "Same Wi-Fi or LAN: one player clicks \"Host a Game\". Everyone else clicks \"Join a Game\": the game "
    "shows up by itself under \"Games on your network\".\n\n"
    "Over the internet: the host's game asks the router to open UDP port 7777 by itself (UPnP). The host "
    "finds the address in the pause menu under \"Invite friends\", with a Copy button. If the router can't "
    "open the port, use a free virtual LAN such as Tailscale or ZeroTier and join with the host's address "
    "there, or forward UDP port 7777 on the router by hand.\n\n"
    "Up to 8 keepers can play. Everyone needs the same version of the game."), **IN)
m.node("CloseButton", "Button", b, theme_type_variation='&"PrimaryButton"', custom_minimum_size=v2(0, 50), text=q("Got it"), **IN)

m.write("scenes/main.tscn", "[gd_scene load_steps=%d format=3]")
