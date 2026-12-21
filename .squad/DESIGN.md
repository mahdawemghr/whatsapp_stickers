# Design direction — Peely, "Sticker sheet" (owner: Maryam)

Chosen by the user on 2026-12-21 (option A of three). Replaces the first
"quiet workbench" direction, which the user found too plain: "simple" means
easy to use, not plain to look at. It should look like an expensive app.

## Concept
The app looks like what it makes. Every pack is a physical sticker sheet: a
saturated colour card, slightly tilted, with die-cut stickers (thick white
edge, soft shadow) stuck on it at small random angles. The chrome around it
is calm and cool so the sheets carry all the colour. One job per screen, one
primary action per screen.

## Type
- Display: **Bricolage Grotesque** (variable, bundled), weight 800, tight
  tracking (-2% to -4%). Used for screen titles, pack names, big numbers.
- Text: **Manrope** (bundled) 500/600/700 for body, labels, buttons.
- Scale: Hero 44/800 (Bricolage), Title 28/800 (Bricolage), Pack name 20/800
  (Bricolage), Body 16/500, Label 14/700, Caption 13/600. Tabular figures for
  counts.

## Colour
- Chrome, light: Mist #EEF0F6 (page), White #FFFFFF, Ink #14163A (text,
  primary button), Slate #5A5F86 (secondary text), Line #D9DCEA.
- Chrome, dark: Night #0F1130, Deep #1A1D45, Ink-on-dark #F2F3FF, Slate #A3A7D0,
  Line #2C3066.
- Sheet colours (pack covers, picked from the pack id so each pack keeps its
  own): Lime #C9F25B, Bubblegum #FF5FA2, Cobalt #2D5BFF, Sun #FFD23F,
  Mint #7CE0C3, Lilac #B9A4FF. Text on each sheet uses its paired ink: dark ink
  everywhere except Cobalt (white). White on Bubblegum is only 2.9:1, so it
  takes dark ink too.
- Primary button: Ink pill with white label (light), white pill with Ink label
  (dark). No orange, no WhatsApp green.
- Error #D6304A.

## Shape, depth
- Sheets: radius 28, tilt alternating about -2.2° / +1.6°.
- Stickers: die-cut white edge (dilate of the sticker's own alpha) plus one
  soft shadow (y 4, blur 10, Ink at 18%). Each sticker is rotated by a stable
  angle from its id, within ±6°.
- Primary pill: height 58, full width.
- No glass, no gradients.

## Icons
- Lucide (lucide_icons_flutter), regular weight. Phosphor dropped: its Flutter
  package is unmaintained and does not compile on Flutter 3.47.

## Motion
- Opening a pack: the sheet card grows into the pack screen header (Hero).
- Signature, **the slap**: a new sticker lands on the sheet from scale 1.25 and
  +14° to its resting angle with a spring (about 520 ms), plus a light haptic tick.
- Sticker press: scale 0.94 while held, 120 ms.
- Reduced motion: no slap and no Hero flight, instant states.

## Screens
1. **Your stickers (home).** Big Bricolage title "Your stickers". Stack of tilted
   pack sheets, each showing up to 4 stickers, the pack name and "12 stickers"
   or "Animated, 7 stickers". Empty: one tilted Lime sheet with three dashed
   sticker slots, "Make your first pack", one line of help, primary pill
   "New pack". With packs: the "New pack" pill floats at the bottom.
2. **Pack.** Sheet header in the pack's colour: name (Bricolage 34), "5 / 30",
   rename button. Below, the stickers on a large sheet of the same colour,
   3 per row on phones, each die-cut and rotated. Add slot is a dashed circle
   with a plus. Tap a sticker for its actions (use as pack icon, delete).
   Bottom primary pill "Add to WhatsApp"; until there are 3 stickers a plain
   line above it says how many more are needed.
3. **Add a sticker.** Bottom sheet with large rows (icon in a coloured circle):
   Photo, Take a photo, Video, and one line explaining still vs animated.
4. **Editor** and **Preview and save** come in Stage B (chat-preview moment).
- Every screen has empty, busy and error states with one clear next action.

## Arabic (added 2026-12-21)
- Follows the phone's language; the home header has a switch that names the other language in its own script (العربية / English). Choice saved in settings.json.
- Arabic display: Lalezar (single heavy weight, never faux-bolded). Arabic text: Readex Pro. Chosen per string with `hasArabic()`, so Latin pack names in an Arabic UI keep Bricolage. No letter-spacing on Arabic ever.
- Layout uses directional insets; the sheet's arrow flips in RTL. Time-based controls (video trim) stay left-to-right in both languages.

## Editor (added 2026-12-21)
- Opens full screen after picking. One square preview, exactly what will be made, on the pack's colour. Pinch/drag to frame, double-tap to reset.
- Caption in the display face with a thick ink outline, 6 fills, top or bottom. White border (photos).
- Video: filmstrip + range; preview loops the pick, muted, at the speed it will play. Over 6 s the pick speeds up to fit (up to 4x) and says so. A quiet note says stickers have no sound (WhatsApp limit).
- Motion: rename/added states use the small spring; "Added to WhatsApp" pill pops its check in. Home sheets deal in once on launch.
