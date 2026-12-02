# Freshly Global Motion System Design

## Goal

Give the Freshly Flutter app a consistent pop/fade motion language inspired by
the motion in `aru-rajaiblis/ingpokos`, while keeping all transitions
slide-free. Set the standalone browser preview viewport to 396×660 logical
pixels.

## Principles

- Use opacity and scale for entry, exit, and press feedback; do not translate
  content along either axis.
- Keep motion parameters in a shared `FreshlyMotion` definition instead of
  repeating durations and curves across components.
- Respect `MediaQuery.disableAnimations` for every custom animation.
- Animate content as a group. Text inside a card follows the card; other text
  follows its page or section. Do not animate individual words or characters.
- Preserve the existing Freshly colors, layouts, navigation, and behavior.

## Motion Behavior

- **Pages:** retain the current fade-and-scale route transition. Use shared
  motion curves and scale parameters without changing route behavior or adding
  a directional transition.
- **Dialogs:** retain the current fade-and-scale pop transition and move its
  explicit timing and curves to shared motion tokens.
- **Cards:** retain the shared `FreshlyCard` fade-and-scale entrance and its
  press feedback. Its child content, including text, animates with the card.
- **Buttons:** retain `FreshlyPillButton` scale feedback on press.
- **Preview navigation:** retain the active icon fade-and-scale change. Replace
  the orange indicator's horizontal `AnimatedAlign` movement with an
  exit-and-enter fade/scale: the old indicator disappears in its current tab
  and the new one appears anchored in the selected tab.
- **Reduced motion:** render the final states immediately and avoid starting
  entrance or press animations when `disableAnimations` is set.

The shared motion definition should expose only values needed by these
components: role-specific durations, pop/settle curves, and scale endpoints.
Keep existing visual timing where it already works; adjust only values needed
to make the interactions feel coherent.

## Preview Viewport

Render the app at exactly 396×660 logical pixels when the browser has enough
space. In smaller windows, fit the same aspect ratio inside the available
width and height, center it, and do not crop it. The preview remains a direct
phone-sized app view without a surrounding webpage frame.

## Scope

- Add a shared motion-token definition under `apps/mobile/lib/core/theme/`.
- Apply it to the existing route transition, pop-dialog helper, shared card and
  button widgets, and preview navigation.
- Change the preview viewport dimensions and update the focused Flutter tests.
- Do not migrate the app to Java or change app features, route destinations,
  screen layouts, or the public web demo.

## Validation

- Verify the preview is 396×660 on a sufficiently large viewport and fits
  proportionally in a smaller viewport.
- Verify route, dialog, card, button, and navbar transitions settle at their
  intended states without a `SlideTransition` or position interpolation.
- Verify reduced-motion settings render final states without custom motion.
- Run the focused motion and preview-navigation tests, the Flutter test suite,
  `dart analyze`, and the existing preview build command.
