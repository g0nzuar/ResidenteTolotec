---
name: Serene Habitat System
colors:
  surface: '#03161a'
  surface-dim: '#03161a'
  surface-bright: '#293c41'
  surface-container-lowest: '#001115'
  surface-container-low: '#0a1e23'
  surface-container: '#0f2227'
  surface-container-high: '#1a2d32'
  surface-container-highest: '#25383d'
  on-surface: '#d1e6ec'
  on-surface-variant: '#bfc8c8'
  inverse-surface: '#d1e6ec'
  inverse-on-surface: '#203338'
  outline: '#899392'
  outline-variant: '#3f4848'
  surface-tint: '#b0cbd1'
  primary: '#b0cbd1'
  on-primary: '#1a3439'
  primary-container: '#7a959a'
  on-primary-container: '#132d32'
  inverse-primary: '#496367'
  secondary: '#78d5df'
  on-secondary: '#00363b'
  secondary-container: '#007c85'
  on-secondary-container: '#d8fbff'
  tertiary: '#d6bdea'
  on-tertiary: '#3b284c'
  tertiary-container: '#9e88b2'
  on-tertiary-container: '#342245'
  error: '#ffb4ab'
  on-error: '#690005'
  error-container: '#93000a'
  on-error-container: '#ffdad6'
  primary-fixed: '#cbe8ed'
  primary-fixed-dim: '#b0cbd1'
  on-primary-fixed: '#031f23'
  on-primary-fixed-variant: '#314b4f'
  secondary-fixed: '#95f1fc'
  secondary-fixed-dim: '#78d5df'
  on-secondary-fixed: '#002023'
  on-secondary-fixed-variant: '#004f55'
  tertiary-fixed: '#f0dbff'
  tertiary-fixed-dim: '#d6bdea'
  on-tertiary-fixed: '#251336'
  on-tertiary-fixed-variant: '#523f64'
  background: '#03161a'
  on-background: '#d1e6ec'
  surface-variant: '#25383d'
typography:
  display-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 40px
    fontWeight: '700'
    lineHeight: 52px
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 32px
    fontWeight: '600'
    lineHeight: 40px
  headline-lg-mobile:
    fontFamily: Plus Jakarta Sans
    fontSize: 28px
    fontWeight: '600'
    lineHeight: 36px
  title-lg:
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
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  label-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '600'
    lineHeight: 20px
    letterSpacing: 0.1px
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  unit: 8px
  touch-target: 56px
  gutter-mobile: 16px
  gutter-desktop: 24px
  margin-mobile: 20px
  margin-desktop: 64px
---

## Brand & Style
The design system focuses on creating an environment of **trust, accessibility, and calm**. Targeted at users aged 40–65+, the aesthetic avoids the frenetic energy of typical tech startups in favor of a **Corporate Modern** style with a soft, tactile touch, now optimized for a sophisticated **Dark Mode** environment.

The personality is approachable yet professional, utilizing a "Soft-Material" approach. It draws inspiration from the mascot’s friendly curves and organic tones, translating them into a UI that feels reliable and easy to navigate in low-light conditions. The primary goal is to reduce cognitive load through generous whitespace, high-contrast typography, and a deep, desaturated palette.

## Colors
The palette has transitioned to a refined dark mode, utilizing deep "pine" neutrals and muted primary tones to ensure a restful but highly legible viewing experience in low-light environments.

- **Primary Slate Blue (#7E999E):** An airy, muted blue-grey used for primary actions and key status indicators. It provides a professional, calming presence against dark backgrounds.
- **Secondary Deep Teal (#2B919B):** A more saturated teal used for secondary UI elements and environmental accents, providing a vibrant but controlled contrast.
- **Tertiary Muted Plum (#7D6890):** A soft, dusty purple used for subtle accents, progress bars, and categorizing secondary information.
- **Neutral / Surface (#2F4247):** This deep pine color forms the foundation of the dark mode, informing the rich background tones and surface containers that reduce eye strain and glare.
- **Text / Ink:** Lightened variations of the neutral palette ensure maximum legibility and better harmonic integration with the primary colors.

## Typography
**Plus Jakarta Sans** is the sole typeface, chosen for its modern, friendly geometry and high legibility. 

To cater to users aged 40–65+, the system defaults to larger base sizes. The **Body-LG (18px)** is the standard for long-form text to ensure readability without strain. Headings use a slightly tighter letter spacing for a more "designed" look, while body text maintains standard spacing for optimal character recognition. Line heights are intentionally generous (1.5x - 1.6x) to prevent lines of text from blurring together, maintaining clarity in the dark mode environment.

## Layout & Spacing
This design system utilizes a **Fluid Grid** model with high-density protection for accessibility. 

- **Touch Targets:** A strict minimum of **56px** is applied to all interactive elements (buttons, icons, list items) to accommodate users with reduced motor precision.
- **Rhythm:** An 8px baseline grid ensures vertical consistency. 
- **Desktop:** A 12-column grid with a max-width of 1280px. Content is centered with wide 64px margins to create a sense of focus and luxury.
- **Mobile:** A 4-column grid with 20px margins. Padding inside containers is increased to prevent the UI from feeling cramped.

## Elevation & Depth
In alignment with Material Design 3, depth in dark mode is conveyed primarily through **Tonal Layers**, where higher elevation is represented by lighter surface colors rather than heavy shadows.

- **Surface Tiers:** The background uses the deepest neutral shade. As elements "rise" in importance or hierarchy, their surface color becomes slightly lighter and more saturated with the primary/neutral tint to stand out.
- **Shadows:** Shadows are used sparingly. In dark mode, they are extra-diffused and utilize a darker, deep-neutral tint to create subtle separation: `0px 4px 20px rgba(0, 0, 0, 0.40)`.
- **Dividers:** Use low-contrast borders (1px solid with 15% opacity) instead of heavy shadows for secondary separation to keep the interface clean and "flat-but-tactile."

## Shapes
The shape language is **Rounded**, echoing the friendly, organic curves of the mascot logo. 

- **Standard Components:** Buttons and input fields use a **0.5rem (8px)** radius.
- **Containers/Cards:** Use **1rem (16px)** to create a soft, protective feel for grouped information.
- **Icons:** Use rounded caps and joins to match the typography and mascot outline style. Avoid sharp 90-degree corners anywhere in the system to maintain the "approachable" brand promise.

## Components
- **Buttons:** All primary buttons are 56px tall. They use a solid fill of the Primary Slate Blue (#7E999E) with high-contrast dark text. Secondary buttons use an outlined style or a muted secondary teal fill.
- **Input Fields:** Outlined style with a 2px stroke when focused. Labels must always be visible (no disappearing placeholders) to assist users with memory or cognitive focus.
- **Cards:** Elevate cards slightly using tonal shifts (lighter surfaces). Use cards to group related data like "Lease Details" or "Payment History."
- **Chips:** Used for filtering and status (e.g., "Paid," "Pending"). They use rounded-pill shapes and low-saturation background tints.
- **Lists:** High-row height (min 64px) with clear dividers. Every list item acts as a large touch target, with a chevron icon to indicate drill-down actions.