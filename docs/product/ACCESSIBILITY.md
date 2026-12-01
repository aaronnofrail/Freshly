# Accessibility Requirements — Freshly

## 1. General Standard

Aim for WCAG 2.2 Level AA where applicable.

Accessibility must be considered throughout development,
not postponed until final UI polishing.

## 2. Color and Contrast

- Maintain sufficient contrast between text and background.
- Check contrast for buttons, inputs, badges, and navigation.
- Do not communicate status using color alone.
- Pair status colors with text labels or other indicators.
- Do not assume all approved palette combinations
  automatically pass contrast requirements.

## 3. Typography and Content

- Use readable font sizes.
- Maintain comfortable line height.
- Avoid tiny metadata for essential information.
- Use clear and consistent terminology.
- Explain uncertain information in plain language.
- Keep form labels persistent.

## 4. Keyboard Accessibility — Web

All interactive elements must be keyboard accessible.

Requirements:
- Logical focus order.
- Visible focus indicators.
- Keyboard-operable navigation.
- Keyboard-operable dialogs.
- Appropriate focus management.
- No keyboard traps.

## 5. Mobile Accessibility

Requirements:
- Screen-reader labels.
- Adequate touch targets.
- Clear selected states.
- Support for system text scaling where practical.
- Appropriate safe-area handling.
- Accessible camera controls.
- Clear error feedback.

## 6. Camera and Image Upload

Camera permission must be:
- Requested in context.
- Explained clearly.
- Optional for core application usage.

Provide alternatives:
- Image upload.
- Manual entry.

Scan feedback must not depend only on animation or color.

## 7. Forms

Requirements:
- Persistent labels.
- Clear required-field indication.
- Helpful validation messages.
- Correct input types.
- Logical field order.
- Error messages associated with the relevant fields.

## 8. Charts and Analytics

- Provide a text summary or accessible data alternative.
- Include units and date ranges.
- Avoid color-only legends.
- Distinguish estimated from recorded metrics.
- Ensure key information remains understandable
  without visual chart interpretation.

## 9. Accessibility Verification

Before completing a page:
- Check contrast.
- Test keyboard navigation.
- Test screen-reader semantics.
- Check mobile touch targets.
- Check enlarged text behavior.
- Verify empty and error states.