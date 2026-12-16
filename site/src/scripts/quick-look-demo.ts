// Drives the hero's Quick Look demo. It behaves like Finder: the arrow keys move between
// files, Space on a selected file opens or closes the preview, and the space key on screen
// does the same for a pointer. Without JavaScript the first preview stays visible.

interface PreviewImage {
  id: string;
  fileName: string;
  details: string;
  light: { srcset: string; alt: string };
  dark: { srcset: string; alt: string };
}

type Appearance = "light" | "dark";

const PRESS_FEEDBACK_MS = 120;
const NAVIGATION_STEP: Record<string, number> = { ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1 };

export function initQuickLookDemo(root: HTMLElement): void {
  const fileTabs = [...root.querySelectorAll<HTMLButtonElement>("[data-file-id]")];
  const panel = root.querySelector<HTMLElement>("#quick-look-panel");
  const previewImage = root.querySelector<HTMLImageElement>("[data-preview-image]");
  const fileName = root.querySelector<HTMLElement>("[data-file-name]");
  const fileDetails = root.querySelector<HTMLElement>("[data-file-details]");
  const spaceKey = root.querySelector<HTMLButtonElement>("[data-space-key]");
  const announcer = root.querySelector<HTMLElement>("[data-announcer]");
  const imagesSource = root.querySelector<HTMLScriptElement>("[data-preview-images]");
  if (!panel || !previewImage || !fileName || !fileDetails || !spaceKey || !announcer || !imagesSource) return;

  const images: PreviewImage[] = JSON.parse(imagesSource.textContent ?? "[]");
  let selectedId = fileTabs.find((tab) => tab.getAttribute("aria-selected") === "true")?.dataset.fileId ?? images[0].id;
  let appearance = (root.dataset.appearance as Appearance) ?? "light";
  let showRequest = 0;

  const isOpen = () => root.dataset.open === "true";

  async function showPreview(): Promise<void> {
    const image = images.find((candidate) => candidate.id === selectedId);
    if (!image) return;
    const request = ++showRequest;
    const variant = image[appearance];

    // Decode off screen first, so the panel never flashes an empty frame between files.
    const loader = new Image();
    loader.sizes = previewImage!.sizes;
    loader.srcset = variant.srcset;
    await loader.decode().catch(() => undefined);
    if (request !== showRequest) return;

    previewImage!.srcset = variant.srcset;
    previewImage!.alt = variant.alt;
    fileName!.textContent = image.fileName;
    fileDetails!.textContent = image.details;
    root.dataset.appearance = appearance;
    panel!.setAttribute("aria-labelledby", `quick-look-file-${image.id}`);
    announcer!.textContent = `${image.fileName}, ${appearance} appearance.`;
  }

  function selectFile(tab: HTMLButtonElement): void {
    for (const candidate of fileTabs) {
      const isSelected = candidate === tab;
      candidate.setAttribute("aria-selected", String(isSelected));
      candidate.tabIndex = isSelected ? 0 : -1;
    }
    tab.focus();
    if (tab.dataset.fileId === selectedId) return;
    selectedId = tab.dataset.fileId!;
    void showPreview();
  }

  function setOpen(shouldOpen: boolean): void {
    root.dataset.open = String(shouldOpen);
    spaceKey!.setAttribute("aria-expanded", String(shouldOpen));
    panel!.inert = !shouldOpen;
    announcer!.textContent = shouldOpen ? "Preview open." : "Preview closed.";
  }

  function pressSpaceKey(): void {
    spaceKey!.dataset.pressed = "true";
    window.setTimeout(() => delete spaceKey!.dataset.pressed, PRESS_FEEDBACK_MS);
    setOpen(!isOpen());
  }

  root.addEventListener("keydown", (event) => {
    const tab = (event.target as HTMLElement).closest<HTMLButtonElement>("[data-file-id]");
    if (!tab) return;

    if (event.key === " ") {
      event.preventDefault();
      pressSpaceKey();
      return;
    }

    const currentIndex = fileTabs.indexOf(tab);
    let nextIndex: number | undefined;
    if (event.key in NAVIGATION_STEP) {
      nextIndex = (currentIndex + NAVIGATION_STEP[event.key] + fileTabs.length) % fileTabs.length;
    } else if (event.key === "Home") {
      nextIndex = 0;
    } else if (event.key === "End") {
      nextIndex = fileTabs.length - 1;
    }
    if (nextIndex === undefined) return;
    event.preventDefault();
    selectFile(fileTabs[nextIndex]);
  });

  for (const tab of fileTabs) {
    tab.addEventListener("click", () => {
      selectFile(tab);
      if (!isOpen()) setOpen(true);
    });
  }

  spaceKey.addEventListener("click", () => setOpen(!isOpen()));

  root.addEventListener("change", (event) => {
    const input = event.target as HTMLInputElement;
    if (input.name !== "quick-look-appearance") return;
    appearance = input.value as Appearance;
    void showPreview();
  });
}
