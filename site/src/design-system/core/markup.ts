// The framework-free description of a component's DOM: a component resolves
// its props into one tree and every adapter renders that same tree, so the
// markup is written once and adapter parity holds by construction. No visual
// decision lives here; the look is owned by the stylesheets.

export type ArcAttributeValue = string | true | false;

export interface ArcElement {
  tag: string;
  attributes: Record<string, ArcAttributeValue>;
  children: ArcNode[];
  /** Marks the native control that receives the consumer's event handlers. */
  control?: true;
}

export type ArcNode = ArcElement | string;

export interface InlineLink {
  href: string;
  text: string;
}

/** Copy that may carry links, such as a consent sentence with its policy linked. */
export type InlineText = string | ReadonlyArray<string | InlineLink>;

export const VOID_TAGS: ReadonlySet<string> = new Set([
  "input",
  "br",
  "hr",
  "img",
  "meta",
  "link",
]);

type AttributeInput = Record<string, string | number | boolean | undefined | null>;

/** Keeps absent, empty and boolean attributes distinct: `""` and `false` are meaningful to an adapter. */
export function attributes(input: AttributeInput): Record<string, ArcAttributeValue> {
  const out: Record<string, ArcAttributeValue> = {};
  for (const [key, value] of Object.entries(input)) {
    if (value === undefined || value === null) continue;
    out[key] = value === true || value === false ? value : String(value);
  }
  return out;
}

export function element(
  tag: string,
  attrs: AttributeInput = {},
  children: ArcNode[] = [],
  options: { control?: boolean } = {},
): ArcElement {
  const node: ArcElement = { tag, attributes: attributes(attrs), children };
  if (options.control) node.control = true;
  return node;
}

export function inlineTextNodes(text: InlineText, linkClass: string): ArcNode[] {
  if (typeof text === "string") return [text];
  return text.map((part) =>
    typeof part === "string"
      ? part
      : element("a", { class: linkClass, href: part.href }, [part.text]),
  );
}

export function inlinePlainText(text: InlineText): string {
  if (typeof text === "string") return text;
  return text.map((part) => (typeof part === "string" ? part : part.text)).join("");
}

/** Links one phrase of a sentence: linkPhrase("Acepto la política.", "política", "/privacidad"). */
export function linkPhrase(sentence: string, phrase: string, href: string): InlineText {
  const at = sentence.indexOf(phrase);
  if (at === -1) throw new Error(`linkPhrase: "${phrase}" does not occur in "${sentence}"`);
  const parts: Array<string | InlineLink> = [];
  if (at > 0) parts.push(sentence.slice(0, at));
  parts.push({ href, text: phrase });
  const rest = sentence.slice(at + phrase.length);
  if (rest) parts.push(rest);
  return parts;
}

/** Joins the ids of the descriptions that are present, in reading order. */
export function describedBy(...ids: Array<string | undefined | false>): string | undefined {
  const present = ids.filter((id): id is string => typeof id === "string" && id.length > 0);
  return present.length > 0 ? present.join(" ") : undefined;
}

export function classNames(...names: Array<string | undefined | false>): string {
  return names
    .map((name) => (typeof name === "string" ? name.trim() : ""))
    .filter(Boolean)
    .join(" ");
}

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

/** The reference rendering every adapter is compared against. */
export function renderArcHtml(node: ArcNode | null): string {
  if (node === null) return "";
  if (typeof node === "string") return escapeHtml(node);
  const attrs = Object.entries(node.attributes)
    .filter((entry): entry is [string, string | true] => entry[1] !== false)
    .map(([key, value]) => (value === true ? ` ${key}` : ` ${key}="${escapeHtml(value)}"`))
    .join("");
  if (VOID_TAGS.has(node.tag)) return `<${node.tag}${attrs}>`;
  return `<${node.tag}${attrs}>${node.children.map(renderArcHtml).join("")}</${node.tag}>`;
}
