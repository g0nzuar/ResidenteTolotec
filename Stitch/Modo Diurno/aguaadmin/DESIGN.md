---
name: AguaAdmin
colors:
  surface: '#f7f9fb'
  surface-dim: '#d8dadc'
  surface-bright: '#f7f9fb'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f2f4f6'
  surface-container: '#eceef0'
  surface-container-high: '#e6e8ea'
  surface-container-highest: '#e0e3e5'
  on-surface: '#191c1e'
  on-surface-variant: '#3e4947'
  inverse-surface: '#2d3133'
  inverse-on-surface: '#eff1f3'
  outline: '#6e7977'
  outline-variant: '#bdc9c6'
  surface-tint: '#006a63'
  primary: '#005c55'
  on-primary: '#ffffff'
  primary-container: '#0f766e'
  on-primary-container: '#a3faef'
  inverse-primary: '#80d5cb'
  secondary: '#545f73'
  on-secondary: '#ffffff'
  secondary-container: '#d5e0f8'
  on-secondary-container: '#586377'
  tertiary: '#005e27'
  on-tertiary: '#ffffff'
  tertiary-container: '#007a35'
  on-tertiary-container: '#a1ffaf'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#9cf2e8'
  primary-fixed-dim: '#80d5cb'
  on-primary-fixed: '#00201d'
  on-primary-fixed-variant: '#00504a'
  secondary-fixed: '#d8e3fb'
  secondary-fixed-dim: '#bcc7de'
  on-secondary-fixed: '#111c2d'
  on-secondary-fixed-variant: '#3c475a'
  tertiary-fixed: '#6bff8f'
  tertiary-fixed-dim: '#4ae176'
  on-tertiary-fixed: '#002109'
  on-tertiary-fixed-variant: '#005321'
  background: '#f7f9fb'
  on-background: '#191c1e'
  surface-variant: '#e0e3e5'
typography:
  display-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 32px
    fontWeight: '700'
    lineHeight: 40px
  headline-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 24px
    fontWeight: '700'
    lineHeight: 32px
  headline-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 22px
    fontWeight: '600'
    lineHeight: 28px
  body-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 18px
    fontWeight: '400'
    lineHeight: 28px
  body-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 17px
    fontWeight: '400'
    lineHeight: 26px
  label-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 16px
    fontWeight: '600'
    lineHeight: 20px
    letterSpacing: 0.1px
  headline-lg-mobile:
    fontFamily: Plus Jakarta Sans
    fontSize: 22px
    fontWeight: '700'
    lineHeight: 28px
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  unit: 8px
  container-padding: 20px
  gutter: 16px
  touch-target-min: 56px
  stack-gap-sm: 12px
  stack-gap-md: 24px
---

## Brand & Style
The design system is built on a foundation of clarity, trust, and extreme accessibility. It serves a demographic that may be new to digital tools, requiring a UI that feels reliable and physically intuitive. 

The aesthetic is **Modern Corporate** with a focus on high-utility Material Design 3 principles. It avoids decorative clutter in favor of a "Utility-First" approach. By using significant white space, high-contrast boundaries, and familiar structural patterns, the interface reduces cognitive load. The emotional goal is to empower users through a sense of mastery over their community's water management, replacing the stress of paperwork with the confidence of a professional digital ledger.

## Colors
The palette is rooted in a deep **Teal Green**, symbolizing water and professional governance. 

- **Primary (#0F766E):** Used for main actions, active navigation states, and primary branding.
- **Secondary (#1E293B):** A dark navy used for text and structural headers to ensure maximum legibility against the light background.
- **Tertiary (#22C55E):** Reserved specifically for "Share to WhatsApp" or "Success" actions, leveraging the familiar branding of the region's most used communication tool.
- **Background (#F8FAFC):** A very light cool gray to reduce eye strain compared to pure white while maintaining high contrast with text.

Ensure all text-on-color combinations pass WCAG AAA standards for the target age group.

## Typography
This design system utilizes **Plus Jakarta Sans** for its exceptional legibility and friendly, open counters which perform well for older eyes. 

The type scale is intentionally oversized. The minimum body size is set to 17px to accommodate users with varying degrees of presbyopia. Weight is used strategically: use **Bold (700)** for primary headings and **Medium (500/600)** for interactive labels to ensure they are perceived as "clickable." Avoid thin font weights entirely.

## Layout & Spacing
The layout follows a **Fluid Grid** model with generous safe areas. 

- **Margins:** 20px on mobile to prevent fingers from obscuring content.
- **Rhythm:** Use an 8px base unit. Vertical spacing between different sections should be 24px (stack-gap-md) to clearly separate concepts.
- **Touch Targets:** A strict minimum height of 56px for all interactive elements (buttons, list items, input fields) to account for reduced motor precision.
- **Form Factors:** On tablet, content should be constrained to a max-width of 720px and centered to prevent long line lengths that are difficult to track while reading.

## Elevation & Depth
To communicate hierarchy, this design system uses **Tonal Layering** and **Ambient Shadows**.

- **Level 0 (Background):** #F8FAFC.
- **Level 1 (Cards):** Pure white (#FFFFFF) with a very soft, diffused shadow (Y: 4, Blur: 12, Opacity: 0.05, Color: #1E293B). 
- **Level 2 (Active Modals/Pickers):** Pure white with a more pronounced shadow to indicate a temporary "over-the-surface" state.

Avoid complex gradients. Depth should feel physical, like paper sheets stacked on a desk, which is a familiar mental model for treasurers accustomed to physical ledger books.

## Shapes
The shape language is **Rounded**, using a 0.5rem (8px) base radius. This creates a friendly, approachable atmosphere that softens the "official" nature of the work.

- **Standard Elements:** 8px (Buttons, Inputs).
- **Cards/Containers:** 16px (rounded-lg) to create a distinct visual container for groups of information like "User Details" or "Payment History."
- **Feedback Indicators:** Use pill-shapes for status tags (e.g., "Paid", "Pending") to differentiate them from actionable buttons.

## Components

### Buttons
- **Primary:** Minimum 56px height. Solid #0F766E background with white 18px bold text.
- **WhatsApp Share:** Solid #22C55E with the WhatsApp icon. Positioned as a prominent secondary action on receipts.
- **Text Buttons:** Used for "Cancel" or "Go Back" – must have 17px underlined or bold text to ensure they aren't missed.

### Cards
All data records (User accounts, monthly debts) must be housed in white cards with 16px corner radius. Use a 2px stroke of #E2E8F0 if the background shadow is insufficient in bright outdoor sunlight (common use case for water field work).

### Inputs
- **Fields:** 56px height, white background, 1px border #CBD5E1. 
- **Labels:** Always visible above the field (never use disappearing placeholder text). Labels should be 16px Bold.
- **Numeric Keyboards:** Default to numeric input for payment amounts to reduce typing errors.

### Lists
List items should be tall (72px+) with a visible separator line and a chevron-right icon to signal that the row is tappable.

### Icons
Use **Material Symbols** (Rounded style). Use a consistent weight of 400. Icons should always be accompanied by text labels where possible to ensure the meaning is never ambiguous.