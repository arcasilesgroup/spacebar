// Contract module: Button semantic HTML, ARIA, and data-attribute contract.
// Zero visual decisions live here — all presentation is owned by styles/button.css.

export const BUTTON_VARIANTS = [
  "primary",
  "soft",
  "outline",
  "secondary",
  "ghost",
  "contrast",
] as const;

export const BUTTON_ACCENTS = [
  "amber",
  "lila",
  "blue",
  "ink",
  "orange",
  "pink",
  "green",
] as const;

export const BUTTON_SIZES = ["sm", "md", "lg"] as const;

export const BUTTON_SURFACES = [
  "canvas",
  "inverse",
  "accent",
  "accent-dark",
] as const;

export const BUTTON_TYPES = ["button", "submit", "reset"] as const;

export type ButtonVariant = (typeof BUTTON_VARIANTS)[number];
export type ButtonAccent = (typeof BUTTON_ACCENTS)[number];
export type ButtonSize = (typeof BUTTON_SIZES)[number];
export type ButtonSurface = (typeof BUTTON_SURFACES)[number];
export type ButtonType = (typeof BUTTON_TYPES)[number];

export interface ButtonContractProps {
  variant?: ButtonVariant;
  accent?: ButtonAccent;
  size?: ButtonSize;
  surface?: ButtonSurface;
  disabled?: boolean;
  loading?: boolean;
  type?: ButtonType;
  href?: string;
  download?: string;
  target?: string;
  rel?: string;
  label?: string;
  id?: string;
  name?: string;
  value?: string;
  form?: string;
  className?: string;
  ariaControls?: string;
  ariaExpanded?: boolean;
  ariaPressed?: boolean;
  ariaDescribedBy?: string;
}

export interface AccessibleNameResolution {
  ariaLabel?: string;
  warning?: string;
}

export interface ButtonElementAttributes {
  tag: "a" | "button";
  class: string;
  "data-variant": ButtonVariant;
  "data-accent": ButtonAccent;
  "data-size": ButtonSize;
  "data-surface": ButtonSurface;
  "data-loading"?: "true";
  "data-disabled"?: "true";
  "data-icon-only"?: "true";
  type?: ButtonType;
  href?: string;
  download?: string;
  target?: string;
  rel?: string;
  disabled?: true;
  "aria-label"?: string;
  "aria-busy"?: "true";
  "aria-disabled"?: "true";
  "aria-controls"?: string;
  "aria-expanded"?: "true" | "false";
  "aria-pressed"?: "true" | "false";
  "aria-describedby"?: string;
  id?: string;
  name?: string;
  value?: string;
  form?: string;
}

export interface ResolvedButtonContract {
  tag: "a" | "button";
  inert: boolean;
  attributes: ButtonElementAttributes;
  warning?: string;
}

/**
 * Enforces WCAG 2.5.3 Label in Name without crashing SSR:
 * - icon-only controls without `label` emit a warning;
 * - an explicit `label` that omits the visible label verbatim warns and drops
 *   the override so the native visible text remains the accessible name.
 */
export function resolveButtonAccessibleName(
  visibleText: string,
  label?: string,
): AccessibleNameResolution {
  const visible = visibleText.trim();
  const explicit = label?.trim();

  if (!visible && !explicit) {
    return {
      warning:
        "Button: icon-only button requires a non-empty `label` accessible name (WCAG 2.5.3 / 4.1.2).",
    };
  }

  if (explicit && visible && !explicit.toLowerCase().includes(visible.toLowerCase())) {
    return {
      warning: `Button: accessible name "${explicit}" must contain visible text "${visible}" verbatim (WCAG 2.5.3 Label in Name).`,
    };
  }

  return { ariaLabel: explicit || undefined };
}

export function resolveButtonContract(
  props: ButtonContractProps,
  options: { visibleText?: string; hasVisibleLabel?: boolean } = {},
): ResolvedButtonContract {
  const variant: ButtonVariant = props.variant ?? "primary";
  const accent: ButtonAccent = props.accent ?? "amber";
  const size: ButtonSize = props.size ?? "md";
  const surface: ButtonSurface = props.surface ?? "canvas";
  const disabled = Boolean(props.disabled);
  const loading = Boolean(props.loading);
  const inert = disabled || loading;

  // Anchors cannot be natively disabled; an inert link renders as a button to expose disabled/busy semantics cleanly.
  const asLink = Boolean(props.href) && !inert;
  const tag: "a" | "button" = asLink ? "a" : "button";

  const visibleText = options.visibleText ?? "";
  const iconOnly = !(options.hasVisibleLabel ?? visibleText.trim().length > 0);
  const { ariaLabel, warning } = resolveButtonAccessibleName(
    iconOnly ? "" : visibleText,
    props.label,
  );

  const classes = ["arc-button", props.className?.trim()].filter(Boolean).join(" ");

  const attributes: ButtonElementAttributes = {
    tag,
    class: classes,
    "data-variant": variant,
    "data-accent": accent,
    "data-size": size,
    "data-surface": surface,
  };

  if (loading) {
    attributes["data-loading"] = "true";
    attributes["aria-busy"] = "true";
    attributes["aria-disabled"] = "true";
  }

  if (disabled) {
    attributes["data-disabled"] = "true";
  }

  if (iconOnly) {
    attributes["data-icon-only"] = "true";
  }

  if (asLink) {
    attributes.href = props.href;
    if (props.download !== undefined) attributes.download = props.download;
    if (props.target !== undefined) attributes.target = props.target;
    const rel = props.rel ?? (props.target === "_blank" ? "noopener noreferrer" : undefined);
    if (rel !== undefined) attributes.rel = rel;
  } else {
    attributes.type = props.type ?? "button";
    if (disabled) attributes.disabled = true;
  }

  if (ariaLabel !== undefined) attributes["aria-label"] = ariaLabel;
  if (props.id !== undefined) attributes.id = props.id;
  if (props.name !== undefined && tag === "button") attributes.name = props.name;
  if (props.value !== undefined && tag === "button") attributes.value = props.value;
  if (props.form !== undefined && tag === "button") attributes.form = props.form;
  if (props.ariaControls !== undefined) attributes["aria-controls"] = props.ariaControls;
  if (props.ariaExpanded !== undefined) attributes["aria-expanded"] = String(props.ariaExpanded) as "true" | "false";
  if (props.ariaPressed !== undefined) attributes["aria-pressed"] = String(props.ariaPressed) as "true" | "false";
  if (props.ariaDescribedBy !== undefined) attributes["aria-describedby"] = props.ariaDescribedBy;

  return { tag, inert, attributes, warning };
}
