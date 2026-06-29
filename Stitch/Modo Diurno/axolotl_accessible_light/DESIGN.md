---
name: Axolotl Accessible Light
colors:
  surface: '#f8f9fa'
  surface-dim: '#d9dadb'
  surface-bright: '#f8f9fa'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f3f4f5'
  surface-container: '#edeeef'
  surface-container-high: '#e7e8e9'
  surface-container-highest: '#e1e3e4'
  on-surface: '#191c1d'
  on-surface-variant: '#3c494c'
  inverse-surface: '#2e3132'
  inverse-on-surface: '#f0f1f2'
  outline: '#6c797d'
  outline-variant: '#bbc9cd'
  surface-tint: '#006879'
  primary: '#006879'
  on-primary: '#ffffff'
  primary-container: '#00b8d4'
  on-primary-container: '#00444f'
  inverse-primary: '#49d7f4'
  secondary: '#4c616c'
  on-secondary: '#ffffff'
  secondary-container: '#cfe6f2'
  on-secondary-container: '#526772'
  tertiary: '#4d6265'
  on-tertiary: '#ffffff'
  tertiary-container: '#96acaf'
  on-tertiary-container: '#2c4043'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#a8edff'
  primary-fixed-dim: '#49d7f4'
  on-primary-fixed: '#001f26'
  on-primary-fixed-variant: '#004e5b'
  secondary-fixed: '#cfe6f2'
  secondary-fixed-dim: '#b4cad6'
  on-secondary-fixed: '#071e27'
  on-secondary-fixed-variant: '#354a53'
  tertiary-fixed: '#d0e7ea'
  tertiary-fixed-dim: '#b4cbce'
  on-tertiary-fixed: '#091f21'
  on-tertiary-fixed-variant: '#364a4d'
  background: '#f8f9fa'
  on-background: '#191c1d'
  surface-variant: '#e1e3e4'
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
    fontWeight: '700'
    lineHeight: 40px
  headline-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 24px
    fontWeight: '600'
    lineHeight: 32px
  body-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 20px
    fontWeight: '400'
    lineHeight: 30px
  body-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 18px
    fontWeight: '400'
    lineHeight: 28px
  label-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 16px
    fontWeight: '600'
    lineHeight: 24px
    letterSpacing: 0.01em
  headline-lg-mobile:
    fontFamily: Plus Jakarta Sans
    fontSize: 28px
    fontWeight: '700'
    lineHeight: 36px
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  unit: 8px
  container-padding: 32px
  gutter: 24px
  stack-sm: 12px
  stack-md: 24px
  stack-lg: 48px
---

## Brand & Style

This design system is inspired by the organic, friendly, and resilient nature of the axolotl, blended with a clean, high-clarity technical aesthetic. The brand personality is **approachable, dependable, and highly legible**, specifically tailored for older adults who require significant visual cues and ease of navigation without sacrificing a modern feel.

The visual style is **Corporate / Modern** with a soft, tactile edge. It prioritizes clarity through generous whitespace and a "calm" interface. By using a light mode foundation with soft pastel backgrounds, we reduce eye strain, while the vibrant cyan primary color provides unmistakable signals for interaction. The inclusion of slate tones adds a layer of professional stability and grounding.

## Colors

The palette is anchored by the **Axolotl Cyan (#00B8D4)**, reserved strictly for primary actions, progress indicators, and key branding moments. To ensure accessibility for seniors, this cyan is paired with high-contrast text.

- **Primary:** Vibrant Cyan for buttons and active states.
- **Secondary:** Slate Blue-Grey for headings and structural elements, providing a softer but equally legible alternative to pure black.
- **Tertiary/Pastels:** Pale Cyan and Soft Mint Green are used for large surface areas and card backgrounds to differentiate content sections without overwhelming the user.
- **Accessibility Note:** All text on background combinations must maintain a minimum contrast ratio of 4.5:1, though 7:1 is preferred for body copy.

## Typography

**Plus Jakarta Sans** was selected for its friendly, open counters and high legibility at larger scales. To accommodate older adults, the "standard" body size is increased to **18px-20px**, significantly larger than the industry average.

Line heights are intentionally generous (minimum 1.5x font size) to prevent "crowding" of text, which helps users with diminishing visual acuity or cognitive load challenges. Weight is used strategically: Bold for hierarchy and Regular for readability. Avoid Light weights entirely as they fail contrast checks for this demographic.

## Layout & Spacing

The design system utilizes a **Fluid Grid** with a maximum content width of 1280px. For the target audience, "Information Density" should be kept low. This means larger margins and wider gutters to prevent accidental taps and to let the interface "breathe."

- **Desktop:** 12-column grid, 32px margins.
- **Tablet:** 8-column grid, 24px margins.
- **Mobile:** 4-column grid, 16px margins.

Interactive elements (buttons, links) must have a minimum touch target size of **48x48px**, regardless of their visual size, to account for motor skill variability.

## Elevation & Depth

To maintain high legibility and a flat, modern aesthetic, this design system uses **Tonal Layers** and **Low-Contrast Outlines** rather than heavy shadows.

- **Level 0 (Surface):** Neutral Grey (#F8F9FA) or White.
- **Level 1 (Cards):** Pure White with a 1px border in Light Slate (#CFD8DC).
- **Level 2 (Interaction):** A very soft, diffused shadow (0px 4px 12px rgba(0,0,0,0.05)) is used only for floating elements like Modals or Menus to separate them from the primary plane.
- **Active State:** Elements use a 2px Cyan stroke when focused or hovered to provide clear visual feedback.

## Shapes

The shape language is **Rounded**, mirroring the soft, friendly silhouette of the axolotl. Sharp corners are avoided to ensure the UI feels safe and non-intimidating. 

Standard components like input fields and buttons use a **0.5rem (8px)** radius. Larger containers like cards use **1rem (16px)** to emphasize the containment of information.

## Components

### Buttons
Primary buttons use the Axolotl Cyan with White text (Bold). Secondary buttons use the Slate Blue-Grey outline with a transparent background. All buttons have a height of 56px to provide a large, easy-to-click target.

### Input Fields
Inputs feature a thick 2px border in Slate Grey when inactive, turning Cyan when focused. Labels must always remain visible (no floating labels that disappear) to assist users with short-term memory or cognitive focus.

### Cards
Cards use the Pale Cyan or Soft Green backgrounds to group related information. Titles within cards should be at least `headline-md`.

### Chips & Tags
Used for filtering or categories, these utilize the pastel palette with dark slate text to ensure they are readable but subordinate to the primary action buttons.

### Checkboxes & Radios
Scaled up by 1.2x from standard sizes. The "check" or "dot" inside should be high-contrast Axolotl Cyan to ensure the state is unmistakable.