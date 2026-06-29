---
name: Luminous Depth
colors:
  surface: '#121414'
  surface-dim: '#121414'
  surface-bright: '#383939'
  surface-container-lowest: '#0d0f0f'
  surface-container-low: '#1a1c1c'
  surface-container: '#1e2020'
  surface-container-high: '#282a2a'
  surface-container-highest: '#333535'
  on-surface: '#e2e2e2'
  on-surface-variant: '#bbc9cd'
  inverse-surface: '#e2e2e2'
  inverse-on-surface: '#2f3131'
  outline: '#869397'
  outline-variant: '#3c494c'
  surface-tint: '#49d7f4'
  primary: '#49d7f4'
  on-primary: '#00363f'
  primary-container: '#00b8d4'
  on-primary-container: '#00444f'
  inverse-primary: '#006879'
  secondary: '#bec9c8'
  on-secondary: '#283232'
  secondary-container: '#3e4949'
  on-secondary-container: '#acb7b7'
  tertiary: '#71d7cd'
  on-tertiary: '#003733'
  tertiary-container: '#4fb8ae'
  on-tertiary-container: '#004540'
  error: '#ffb4ab'
  on-error: '#690005'
  error-container: '#93000a'
  on-error-container: '#ffdad6'
  primary-fixed: '#a8edff'
  primary-fixed-dim: '#49d7f4'
  on-primary-fixed: '#001f26'
  on-primary-fixed-variant: '#004e5b'
  secondary-fixed: '#dae5e4'
  secondary-fixed-dim: '#bec9c8'
  on-secondary-fixed: '#141d1d'
  on-secondary-fixed-variant: '#3e4949'
  tertiary-fixed: '#8ef4e9'
  tertiary-fixed-dim: '#71d7cd'
  on-tertiary-fixed: '#00201d'
  on-tertiary-fixed-variant: '#00504a'
  background: '#121414'
  on-background: '#e2e2e2'
  surface-variant: '#333535'
typography:
  headline-xl:
    fontFamily: Manrope
    fontSize: 40px
    fontWeight: '700'
    lineHeight: 52px
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Manrope
    fontSize: 32px
    fontWeight: '600'
    lineHeight: 40px
    letterSpacing: -0.01em
  headline-lg-mobile:
    fontFamily: Manrope
    fontSize: 28px
    fontWeight: '600'
    lineHeight: 36px
  body-lg:
    fontFamily: Work Sans
    fontSize: 18px
    fontWeight: '400'
    lineHeight: 28px
  body-md:
    fontFamily: Work Sans
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  label-caps:
    fontFamily: JetBrains Mono
    fontSize: 14px
    fontWeight: '500'
    lineHeight: 20px
    letterSpacing: 0.05em
  button-text:
    fontFamily: Work Sans
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  unit: 8px
  gutter: 24px
  margin-mobile: 16px
  margin-desktop: 40px
  button-height: 56px
  input-height: 56px
  touch-target-min: 48px
---

## Brand & Style

This design system is engineered for administrative clarity and technical precision, specifically catering to a demographic aged 40-65. The brand personality is **reliable, professional, and high-visibility**, drawing inspiration from the biological resilience of the axolotl and the systematic nature of aquatic infrastructure.

The visual style is **Corporate Modern with Tactile hints**. It prioritizes readability and ease of interaction through high-contrast elements, generous hit areas, and a structured layout. The interface aims to evoke a sense of calm control, using depth and subtle gradients to guide the eye through complex administrative workflows without causing visual fatigue.

## Colors

The palette is derived directly from the "ajolotito" logo, optimized for a high-contrast dark mode. 

- **Primary Cyan (#00B8D4):** Used for critical actions, active states, and primary branding. It provides a vibrant focal point against dark backgrounds.
- **Secondary Slate/Charcoal (#2D3737):** Utilized for structural elements, sidebars, and containers to provide depth without the harshness of pure black.
- **Dark Mode Strategy:** To support users aged 40-65, we avoid pure black (#000000) for the background to reduce "halation" (glowing effect around white text). Instead, we use a deep neutral charcoal (#121414). All text-to-background ratios must exceed 7:1 for headers and 4.5:1 for body text to ensure maximum accessibility.

## Typography

Typography is scaled up to accommodate visual changes associated with aging. **Manrope** provides a modern, geometric feel for headings, while **Work Sans** is chosen for the body for its exceptional legibility and open apertures.

- **Legibility First:** Body text never drops below 16px. The primary reading size is set at 18px to reduce eye strain.
- **Monospaced Utility:** **JetBrains Mono** is used for data points, IDs, and status labels to provide a distinct visual "click" for technical information.
- **Contrast:** High-weight headers ensure clear section hierarchy.

## Layout & Spacing

The design system utilizes a **12-column fluid grid** for desktop and a **4-column grid** for mobile. 

- **Density:** We employ a "Low Density, High Clarity" model. Spacing is generous to prevent accidental clicks and visual clutter.
- **Tall Interaction Zones:** To assist with motor precision, all primary interactive elements—including buttons and form fields—maintain a mandatory height of **56px**.
- **Visual Rhythm:** Spacing follows an 8px linear scale. Large 40px margins on desktop create a "framed" feeling that anchors the content.

## Elevation & Depth

Depth is conveyed through **Tonal Layering** and **Subtle Inner Glows**, mimicking the bioluminescent and translucent quality of an axolotl.

- **Stacking:** Surface levels are defined by color rather than heavy shadows. The background is the darkest level (#121414), containers are slightly lighter (#1E2323), and active cards are the lightest (#2D3737).
- **Shadows:** When used, shadows are "Ambient": large blur (24px), low opacity (40%), and tinted with the secondary Slate color to maintain a cohesive dark environment.
- **Borders:** Low-opacity primary cyan borders (15% alpha) are used to define container boundaries, ensuring edges are visible even at low brightness settings.

## Shapes

The shape language is **Rounded**, reflecting the soft, organic silhouette of the brand mascot. 

- **Radius Scale:** Standard components (buttons, inputs) use a **0.5rem (8px)** radius. Larger cards and modals use **1rem (16px)** to soften the overall appearance of the interface.
- **Consistency:** Avoid sharp 90-degree corners to maintain a friendly, approachable administrative environment.

## Components

- **Buttons:** Must be 56px tall. Primary buttons use the Cyan (#00B8D4) with dark text for maximum contrast. Hover states should include a subtle outer glow (bloom effect).
- **Input Fields:** 56px height with a 1.5pt border. The active state uses a Primary Cyan border and a soft inner tint. Labels should remain visible above the field (no floating labels that disappear).
- **Cards:** Use a background of #1E2323. For accessibility, cards should have a 1px border of #2D3737 to distinguish them from the background.
- **Chips/Status Tags:** Use the secondary slate background with high-contrast text. Status indicators (errors/success) should use both color and icons to ensure accessibility for color-blind users.
- **Lists:** High-density lists are avoided. Each list item should have a minimum height of 64px with clear dividers.